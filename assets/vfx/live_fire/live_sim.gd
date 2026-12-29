extends RefCounted

const SOURCE := "res://assets/vfx/live_fire/live_fire.glsl"
const FACTS := 176
const ROUNDS := 14
const STEP := 1.0 / 60.0
const MOST_STEPS := 3

static var _shaders: Dictionary[String, RID] = {}
static var _lines: Dictionary[String, RID] = {}
static var _sampler: RID
static var _spare: Array[RefCounted] = []

var fire := Texture3DRD.new()
var glow := Texture3DRD.new()
var grid: Vector3i
var source := SOURCE
var facts := FACTS

var _textures: Dictionary[StringName, RID] = {}
var _sets: Dictionary[StringName, RID] = {}
var _now: RID
var _time := randf() * 300.0
var _turn := randf()
var _owed := 0.0
var _gone := false
var _odd := false


func _init(size: Vector3i) -> void:
	grid = size


static func can_run() -> bool:
	return RenderingServer.get_rendering_device() != null


static func prepare(from: String = SOURCE) -> void:
	RenderingServer.call_on_render_thread(_make_shared.bind(from))


static func take(size: Vector3i, from: String = SOURCE, facts_size: int = FACTS) -> RefCounted:
	for sim in _spare:
		if sim.grid == size and sim.source == from:
			_spare.erase(sim)
			return sim
	var made: RefCounted = (load("res://assets/vfx/live_fire/live_sim.gd") as GDScript).new(size)
	made.source = from
	made.facts = facts_size
	RenderingServer.call_on_render_thread(made._make)
	return made


static func give(sim: RefCounted) -> void:
	_spare.append(sim)


static func drop_spare(from: String) -> void:
	for sim in _spare.duplicate():
		if sim.source == from:
			_spare.erase(sim)
			sim.drop()


static func drop_all() -> void:
	for sim in _spare:
		sim.drop()
	_spare.clear()
	RenderingServer.call_on_render_thread(_drop_shared)


static func _drop_shared() -> void:
	var rd := RenderingServer.get_rendering_device()
	for key in _lines:
		rd.free_rid(_lines[key])
	for key in _shaders:
		rd.free_rid(_shaders[key])
	if _sampler.is_valid():
		rd.free_rid(_sampler)
	_lines.clear()
	_shaders.clear()
	_sampler = RID()


func drop() -> void:
	_gone = true
	fire.texture_rd_rid = RID()
	glow.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(_free_all)


func _free_all() -> void:
	var rd := RenderingServer.get_rendering_device()
	for key in _textures:
		rd.free_rid(_textures[key])
	if _now.is_valid():
		rd.free_rid(_now)


func start(recorded: RID, now: PackedFloat32Array) -> void:
	_owed = 0.0
	RenderingServer.call_on_render_thread(_seed.bind(recorded, now.to_byte_array()))


func start_cold() -> void:
	_owed = 0.0
	RenderingServer.call_on_render_thread(_wipe)


func run(delta: float, now: PackedFloat32Array) -> void:
	run_steps(steps(delta), now)


func steps(delta: float) -> int:
	_owed = minf(_owed + delta, STEP * MOST_STEPS)
	var count := int((_owed + 0.0001) / STEP)
	_owed -= count * STEP
	return count


## Works out only the cells from first to last along x, all if last is 0
func run_steps(count: int, now: PackedFloat32Array, first: int = 0, last: int = 0) -> void:
	if count > 0:
		RenderingServer.call_on_render_thread(_run.bind(count, now.to_byte_array(), first, last))


func _texture(key: StringName, format_of: RenderingDevice.DataFormat, size: Vector3i) -> void:
	var rd := RenderingServer.get_rendering_device()
	var format := RDTextureFormat.new()
	format.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	format.format = format_of
	format.width = size.x
	format.height = size.y
	format.depth = size.z
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_textures[key] = rd.texture_create(format, RDTextureView.new())
	rd.texture_clear(_textures[key], Color(0, 0, 0, 0), 0, 1, 0, 1)


static func _make_shared(from: String) -> void:
	if _shaders.has(from + "heat"):
		return
	var rd := RenderingServer.get_rendering_device()
	var file: RDShaderFile = load(from)
	for key in file.get_version_list():
		_shaders[from + key] = rd.shader_create_from_spirv(file.get_spirv(key), "live_fire_" + key)
		_lines[from + key] = rd.compute_pipeline_create(_shaders[from + key])
	if _sampler.is_valid():
		return
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_sampler = rd.sampler_create(state)


func _make() -> void:
	_make_shared(source)
	for key: StringName in [&"flow", &"flow_b", &"curl"]:
		_texture(key, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, grid / 2)
	for key: StringName in [&"parted", &"press_a", &"press_b"]:
		_texture(key, RenderingDevice.DATA_FORMAT_R16_SFLOAT, grid / 2)
	for key: StringName in [&"heat", &"heat_b", &"shown"]:
		_texture(key, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, grid)
	for key: StringName in [&"glow", &"glow_b"]:
		_texture(key, RenderingDevice.DATA_FORMAT_R16_SFLOAT, grid / 4)
	_now = RenderingServer.get_rendering_device().uniform_buffer_create(facts)
	_sets[&"curl"] = _bind(&"curl", [&"flow"], [&"curl"])
	_sets[&"flow_0"] = _bind(&"flow", [&"flow", &"heat", &"curl"], [&"flow_b"])
	_sets[&"flow_1"] = _bind(&"flow", [&"flow", &"heat_b", &"curl"], [&"flow_b"])
	_sets[&"divide"] = _bind(&"divide", [&"flow_b"], [&"parted"])
	_sets[&"press_a"] = _bind(&"press", [], [&"parted", &"press_a", &"press_b"])
	_sets[&"press_b"] = _bind(&"press", [], [&"parted", &"press_b", &"press_a"])
	_sets[&"settle"] = _bind(&"settle", [&"flow_b", &"press_a"], [&"flow"])
	_sets[&"heat_0"] = _bind(&"heat", [&"flow", &"heat"], [&"heat_b"])
	_sets[&"heat_1"] = _bind(&"heat", [&"flow", &"heat_b"], [&"heat"])
	_sets[&"shown_0"] = _bind(&"shown", [&"flow", &"heat"], [&"shown"])
	_sets[&"shown_1"] = _bind(&"shown", [&"flow", &"heat_b"], [&"shown"])
	_sets[&"glow_0"] = _bind(&"glow", [&"shown", &"glow"], [&"glow_b"])
	_sets[&"glow_1"] = _bind(&"glow", [&"shown", &"glow_b"], [&"glow"])
	fire.texture_rd_rid = _textures[&"shown"]
	glow.texture_rd_rid = _textures[&"glow"]


func _bind(key: StringName, seen: Array[StringName], written: Array[StringName], recorded: RID = RID()) -> RID:
	var parts: Array[RDUniform] = []
	var add := func(kind: RenderingDevice.UniformType, ids: Array[RID]) -> void:
		var part := RDUniform.new()
		part.uniform_type = kind
		part.binding = parts.size()
		for id in ids:
			part.add_id(id)
		parts.append(part)
	add.call(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_now] as Array[RID])
	for what in seen:
		add.call(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_sampler, recorded if what == &"recorded" else _textures[what]] as Array[RID])
	for what in written:
		add.call(RenderingDevice.UNIFORM_TYPE_IMAGE, [_textures[what]] as Array[RID])
	return RenderingServer.get_rendering_device().uniform_set_create(parts, _shaders[source + key], 0)


func _go(key: StringName, sets: Array[RID], size: Vector3i, first: int = 0, last: int = 0) -> void:
	var rd := RenderingServer.get_rendering_device()
	var step := PackedFloat32Array([STEP, _time, _turn, first]).to_byte_array()
	var wide := size.x if last == 0 else (last - first) * size.x / grid.x
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, _lines[source + key])
	for i in sets.size():
		if i > 0:
			rd.compute_list_add_barrier(list)
		rd.compute_list_bind_uniform_set(list, sets[i], 0)
		rd.compute_list_set_push_constant(list, step, step.size())
		rd.compute_list_dispatch(list, ceili(wide / 4.0), ceili(size.y / 4.0), ceili(size.z / 4.0))
	rd.compute_list_end()


func _run(count: int, now: PackedByteArray, first: int = 0, last: int = 0) -> void:
	if _gone:
		return
	RenderingServer.get_rendering_device().buffer_update(_now, 0, now.size(), now)
	var rounds: Array[RID] = []
	for i in ROUNDS / 2:
		rounds.append_array([_sets[&"press_a"], _sets[&"press_b"]])
	for i in count:
		_time += STEP
		var side := "_1" if _odd else "_0"
		_go(&"curl", [_sets[&"curl"]], grid / 2, first, last)
		_go(&"flow", [_sets["flow" + side]], grid / 2, first, last)
		_go(&"divide", [_sets[&"divide"]], grid / 2, first, last)
		_go(&"press", rounds, grid / 2, first, last)
		_go(&"settle", [_sets[&"settle"]], grid / 2, first, last)
		_go(&"heat", [_sets["heat" + side]], grid, first, last)
		_odd = not _odd
	_show(first, last)


func _seed(recorded: RID, now: PackedByteArray) -> void:
	if _gone:
		return
	var rd := RenderingServer.get_rendering_device()
	rd.buffer_update(_now, 0, now.size(), now)
	for key: StringName in [&"press_a", &"press_b", &"glow"]:
		rd.texture_clear(_textures[key], Color(0, 0, 0, 0), 0, 1, 0, 1)
	_odd = false
	var once := _bind(&"seed", [&"recorded"], [&"flow", &"heat"], RenderingServer.texture_get_rd_texture(recorded))
	_go(&"seed", [once], grid)
	rd.free_rid(once)
	_show()


func _wipe() -> void:
	for key in _textures:
		RenderingServer.get_rendering_device().texture_clear(_textures[key], Color(0, 0, 0, 0), 0, 1, 0, 1)


func _show(first: int = 0, last: int = 0) -> void:
	_go(&"shown", [_sets["shown_1" if _odd else "shown_0"]], grid, first, last)
	_go(&"glow", [_sets[&"glow_0"], _sets[&"glow_1"], _sets[&"glow_0"], _sets[&"glow_1"]], grid / 4, first, last)
