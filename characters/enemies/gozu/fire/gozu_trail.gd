## One body of fire along a lane that grows behind Gozu and goes out from its oldest end
extends MeshInstance3D

const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const Sim := preload("res://assets/vfx/live_fire/live_sim.gd")
const SOURCE := "res://characters/enemies/gozu/fire/gozu_fire.glsl"
const FACTS := 592
const Lane := preload("res://characters/enemies/gozu/fire/gozu_lane.gd")
const LOOK := preload("res://characters/enemies/gozu/fire/gozu_fire.gdshader")
const GRID := Vector3i(448, 56, 80)
const CELL := 0.025
const TALL := GRID.y * CELL
const START := 14.0
const LONGEST := (GRID.x - 2 * START) * CELL
const HALF := 0.63
const LUMPS := 8.0
const PACE := 1.1
const TUNE: Array[float] = [350.0, 0.8, 650.0, 0.6, 3.2, 18.0, 3.0, 11.0]
const LOW_FUEL := 0.15
const RIM_FUEL := 0.35
const PEAKS := 1.0
const DYING := Vector2(2.25, 3.0)
const DEAD := 3.7
const SAMPLES := 64
const MARGIN := 0.4

var running := true

var _lane: Lane
var _sim: Sim
var _look := ShaderMaterial.new()
var _path: Image
var _shown_path: ImageTexture
var _long := 0.0
var _player: Player

func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = BoxMesh.new()
	_look.shader = LOOK
	_look.set_shader_parameter(&"grid", Vector3(GRID))
	_look.set_shader_parameter(&"bent", true)
	_look.set_shader_parameter(&"start", START)
	_look.set_shader_parameter(&"foot", 0.09)
	_look.set_shader_parameter(&"finest", 1.6)
	_look.set_shader_parameter(&"solid", 38.0)
	material_override = _look

static func along(parent: Node, lane: Lane) -> MeshInstance3D:
	var trail: MeshInstance3D = new()
	trail._lane = lane
	parent.add_child(trail)
	trail._begin()
	return trail

func _begin() -> void:
	_path = Image.create_empty(SAMPLES, 2, false, Image.FORMAT_RGBAF)
	_shown_path = ImageTexture.create_from_image(_path)
	_sim = Sim.take(GRID, SOURCE, FACTS)
	_sim.start_cold()
	LiveFire.others += 1
	_look.set_shader_parameter(&"path", _shown_path)
	_look.set_shader_parameter(&"fire", _sim.fire)
	_look.set_shader_parameter(&"glow", _sim.glow)
	_bend()

func _enter_tree() -> void:
	LiveFire.hold()

func _exit_tree() -> void:
	if _sim != null:
		material_override = null
		Sim.give(_sim)
		_sim = null
		LiveFire.others -= 1
	LiveFire.let_go()

func _process(delta: float) -> void:
	if _sim == null or not is_instance_valid(_lane):
		hide()
		return
	if _long != _lane.front:
		_bend()
	var ages := _lane.ages(DYING.x)
	var tail := 0
	while tail < ages.size() and ages[tail] > DEAD:
		tail += 1
	var first := tail * 8.0 if tail > 0 else -100.0
	_look.set_shader_parameter(&"burns", Vector2(first, GRID.x))
	visible = _lane.front > 0.0 and _lane.youngest() < DEAD
	var count := _sim.steps(delta * PACE)
	if count > 0 and visible:
		_sim.run_steps(count, _now(ages), maxi(int(first), 0), mini(ceili((_front() + 48.0) / 8.0) * 8, GRID.x))

func _front() -> float:
	return START + minf(_lane.front, LONGEST) / CELL

## Lays the block over the way as it is now
func _bend() -> void:
	_long = _lane.front
	var centers: Array[Vector3] = _lane.centers
	var last := mini(ceili(_long / Lane.ROW) + 1, centers.size() - 1)
	var from := centers[0]
	var chord := (centers[last] - from) * Vector3(1, 0, 1)
	var forward := chord.normalized() if last > 0 else Vector3.FORWARD
	var frame := Transform3D(Basis(forward, Vector3.UP, forward.cross(Vector3.UP)), from)
	var back := frame.affine_inverse()
	var points: Array[Vector3] = []
	var ways: Array[Vector2] = []
	var low := Vector3(-MARGIN, 0.0, 0.0)
	var high := Vector3(chord.length() + MARGIN, 0.0, 0.0)
	for i in last + 1:
		var point := back * centers[i]
		points.append(point)
		low = low.min(point)
		high = high.max(point)
	for i in last + 1:
		var way := points[mini(i + 1, last)] - points[maxi(i - 1, 0)]
		ways.append(Vector2(way.x, way.z).normalized() if last > 0 else Vector2(1, 0))
	low -= Vector3(0.0, 0.12, GRID.z * CELL * 0.55)
	high += Vector3(0.0, TALL, GRID.z * CELL * 0.55)
	var at := 0
	for i in SAMPLES:
		var x := lerpf(low.x, high.x, i / (SAMPLES - 1.0))
		while at < last - 1 and points[at + 1].x < x:
			at += 1
		var a := points[at]
		var b := points[mini(at + 1, last)]
		var share := clampf((x - a.x) / maxf(b.x - a.x, 0.001), 0.0, 1.0) if last > 0 else 0.0
		var on := a.lerp(b, share)
		var way := ways[at].lerp(ways[mini(at + 1, last)], share).normalized()
		var past := x - on.x
		_path.set_pixel(i, 0, Color((on.z + past * way.y / maxf(way.x, 0.2)) / TALL, on.y / TALL, ((at + share) * Lane.ROW + past / maxf(way.x, 0.2)) / TALL, lerpf(_lane.tilts[at], _lane.tilts[mini(at + 1, last)], share)))
		_path.set_pixel(i, 1, Color(way.x, way.y, 0.0, 0.0))
	_shown_path.update(_path)
	global_transform = frame.scaled_local(Vector3.ONE * TALL)
	custom_aabb = AABB(low / TALL, (high - low) / TALL)
	_look.set_shader_parameter(&"low_corner", low / TALL)
	_look.set_shader_parameter(&"high_corner", high / TALL)

func _now(ages: PackedFloat32Array) -> PackedFloat32Array:
	var data := PackedFloat32Array([GRID.x, GRID.y, GRID.z, 0.0, 0.0, 0.0, 0.0, _front(), HALF / CELL, START, LUMPS, 5.0, LOW_FUEL, RIM_FUEL, PEAKS, 1.0 if running else 0.0])
	data.append_array(TUNE)
	data.append_array(_push())
	data.append_array([0.0, 0.0, DYING.x, DYING.y, 0.0, 0.0, 0.0, 0.0])
	var none := PackedFloat32Array()
	none.resize(16 + 24)
	data.append_array(none)
	data.append_array(ages)
	return data

func _push() -> PackedFloat32Array:
	var none := PackedFloat32Array()
	none.resize(12)
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null or _player.velocity.length() < 0.2:
		return none
	var local := global_transform.orthonormalized().affine_inverse() * _player.global_position
	var x := local.x / TALL
	var low: float = (_look.get_shader_parameter(&"low_corner") as Vector3).x
	var high: float = (_look.get_shader_parameter(&"high_corner") as Vector3).x
	if x < low or x > high:
		return none
	var i := clampi(roundi((x - low) / (high - low) * (SAMPLES - 1)), 0, SAMPLES - 1)
	var here := _path.get_pixel(i, 0) * TALL
	var way := _path.get_pixel(i, 1)
	var off := local.z - here.r
	if absf(off) > 1.4 or absf(local.y - here.g) > 1.5:
		return none
	var cells := Vector3(START + (here.b + off * way.g) / CELL, (local.y - here.g) / CELL, off * way.r / CELL + GRID.z * 0.5)
	var move := global_basis.orthonormalized().inverse() * _player.velocity / CELL / PACE
	return PackedFloat32Array([cells.x, cells.y + 6.0, cells.z, 0.5 / CELL, cells.x, cells.y + 38.0, cells.z, 0.0, move.x * way.r + move.z * way.g, move.y, move.z * way.r - move.x * way.g, 1.0])
