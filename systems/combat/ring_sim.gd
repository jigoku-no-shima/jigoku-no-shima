## The one strip of fire that every wall of fire is made of, its two ends joined
extends "res://assets/vfx/live_fire/live_sim.gd"

const FIRE := "res://systems/combat/ring_fire.glsl"
const STRIP := Vector3i(384, 96, 40)
const PACE := 0.8
const TUNE: Array[float] = [530.0, 0.25, 1000.0, 0.6, 1.8, 24.0, 3.0, 11.0]
const HALF := 12.0
const LUMPS := 7.5
const LOW_FUEL := 0.1
const RIM_FUEL := 0.5
const PEAKS := 1.1
const KICK := 500.0
const UPRIGHT := 4.0
const KICK_STEPS := 30

var done := 0

var _round: RID


func _init(size: Vector3i = STRIP) -> void:
	super(size)
	source = FIRE
	RenderingServer.call_on_render_thread(_make)


func _make() -> void:
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_round = RenderingServer.get_rendering_device().sampler_create(state)
	super()


func _free_all() -> void:
	super()
	RenderingServer.get_rendering_device().free_rid(_round)


func _bind(key: StringName, seen: Array[StringName], written: Array[StringName], _recorded: RID = RID()) -> RID:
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
		add.call(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_round, _textures[what]] as Array[RID])
	for what in written:
		add.call(RenderingDevice.UNIFORM_TYPE_IMAGE, [_textures[what]] as Array[RID])
	return RenderingServer.get_rendering_device().uniform_set_create(parts, _shaders[source + key], 0)


func burn(delta: float, fed: float) -> void:
	var count := steps(delta * PACE)
	if count > 0:
		done += count
		run_steps(count, _facts(fed))


func _facts(fed: float) -> PackedFloat32Array:
	var data := PackedFloat32Array([grid.x, grid.y, grid.z, 0.0, 0.0, 0.0, 0.0, 0.0])
	data.append_array([HALF, 0.0, LUMPS, 5.0, LOW_FUEL, RIM_FUEL, PEAKS, 0.0])
	data.append_array(TUNE)
	var none := PackedFloat32Array()
	none.resize(20)
	data.append_array(none)
	data[36] = fed
	data[37] = KICK if done < KICK_STEPS else 0.0
	data[38] = UPRIGHT
	return data
