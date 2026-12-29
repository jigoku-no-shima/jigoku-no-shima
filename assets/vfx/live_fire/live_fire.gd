extends MultiMeshInstance3D

const Sim := preload("res://assets/vfx/live_fire/live_sim.gd")
const WIND_WAY := Vector3(0.981, 0.0, 0.196)
const PASS_AREA := Rect2(212.0, 212.0, 243.0, 136.0)
const MOST_LIVE := 4
const KEEP := 1.15
const FADE := 0.7
const FRAMES := 64
const FRAME_RATE := 24.0
const TUNE: Array[float] = [270.0, 0.55, 560.0, 0.7, 1.4, 16.0, 6.0, 11.0]

static var _clock := 0.0
static var _ticked := -1
static var _fires := 0
static var _live := 0
## Live fires that something outside this script burns, counted in the limit
static var others := 0
static var _near := PackedFloat32Array()
static var _reach := INF

@export var grid := Vector3i(64, 96, 64)
## Radius of the bed as a share of the height
@export var bed_wide := 0.208
@export var bed_long := 0.0
@export var lumps := 9.5
@export var pace := 1.0
@export var windy := 1.0
@export var live_from := 10.0
@export var cools_alone := 0.0

var _sim: Sim
var _look: ShaderMaterial
var _seen: VisibleOnScreenNotifier3D
var _alive := 0.0
var _seed := 0.0
var _before := Vector3.INF
var _drag := Vector3.ZERO
var _player: Player


func _enter_tree() -> void:
	hold()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seed = randf()
	set_instance_shader_parameter(&"own_seed", _seed)
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = custom_aabb
	add_child(_seen)


func _exit_tree() -> void:
	_stop()
	_before = Vector3.INF
	let_go()


static func hold() -> void:
	_fires += 1
	if _fires == 1 and Sim.can_run():
		Sim.prepare()


static func let_go() -> void:
	_fires -= 1
	if _fires == 0 and Sim.can_run():
		Sim.drop_all()


func is_live() -> bool:
	return _sim != null


static func live_count() -> int:
	return _live


func _process(delta: float) -> void:
	if _ticked != Engine.get_process_frames():
		_ticked = Engine.get_process_frames()
		_clock = fmod(_clock + delta, 3600.0)
		_near.sort()
		var most := maxi(MOST_LIVE - others, 0)
		_reach = _near[most] if _near.size() > most else INF
		_near.clear()
	if delta <= 0.0:
		return
	if not is_visible_in_tree():
		_stop()
		return
	var spot := global_position
	var move := (spot - _before) / delta if _before != Vector3.INF else Vector3.ZERO
	_before = spot
	_drag = _drag.lerp(-move.limit_length(8.0) * 0.1 if move.length() < 30.0 else Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	_base_look().set_shader_parameter(&"clock", _clock)
	set_instance_shader_parameter(&"lean", _lean())
	_choose(delta)


func _choose(delta: float) -> void:
	if not Sim.can_run():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _seen.is_on_screen():
		_stop()
		return
	var away := camera.global_position.distance_to(global_position) / live_from / (KEEP if _sim != null else 1.0)
	var want := away < 1.0
	if want:
		_near.append(away)
		want = away < _reach
	if _sim == null:
		if want and _live < MOST_LIVE - others:
			_start()
		return
	_alive = move_toward(_alive, 1.0 if want else 0.0, delta / FADE)
	set_instance_shader_parameter(&"alive", smoothstep(0.0, 1.0, _alive))
	_look.set_shader_parameter(&"clock", _clock)
	if _alive <= 0.0:
		_stop()
	else:
		_sim.run(delta * pace, _now(delta))


func _start() -> void:
	_live += 1
	_sim = Sim.take(grid)
	_look = _base_look().duplicate()
	_look.set_shader_parameter(&"fire", _sim.fire)
	_look.set_shader_parameter(&"glow", _sim.glow)
	material_override = _look
	_sim.start((_look.get_shader_parameter(&"recorded") as Texture3D).get_rid(), _now(0.0))


func _stop() -> void:
	if _sim == null:
		return
	_live -= 1
	_alive = 0.0
	set_instance_shader_parameter(&"alive", 0.0)
	material_override = null
	_look = null
	Sim.give(_sim)
	_sim = null


func _base_look() -> ShaderMaterial:
	return multimesh.mesh.surface_get_material(0)


func _wind() -> float:
	var at := Vector2(global_position.x, global_position.z)
	var along := at.dot(Vector2(WIND_WAY.x, WIND_WAY.z))
	var breeze := 0.36 + 0.2 * sin(_clock * 0.52 - along * 0.11) + 0.1 * sin(_clock * 0.87 - along * 0.2 + at.y * 0.09)
	return (breeze + (0.35 if PASS_AREA.has_point(at) else 0.0)) * windy


func _turn() -> Basis:
	if bed_long <= 0.0:
		return Basis.IDENTITY
	var side := (global_basis.x * Vector3(1, 0, 1)).normalized()
	return Basis(side, Vector3.UP, side.cross(Vector3.UP))


func _lean() -> Vector3:
	return _turn().inverse() * (WIND_WAY * _wind() * 0.4 + _drag * Vector3(1, 0, 1)).limit_length(0.9)


func _to_grid(spot: Vector3) -> Vector3:
	var local := _turn().inverse() * (spot - global_position) / global_basis.y.length()
	local -= _lean() * local.y
	return local * grid.y + Vector3(grid.x * 0.5, 0, grid.z * 0.5)


func _now(delta: float) -> PackedFloat32Array:
	var blow := _turn().inverse() * WIND_WAY * maxf(_wind() - 0.36 * windy, 0.0) * 150.0
	var data := PackedFloat32Array([grid.x, grid.y, grid.z, cools_alone, blow.x, 0.0, blow.z, 0.0])
	data.append_array([bed_wide * grid.y, bed_long * grid.y, lumps, 5.0, 0.0, 0.0, 0.2, 0.72])
	data.append_array(TUNE)
	data.append_array(_push(delta))
	var beat := (_clock + _seed * 9.0) * FRAME_RATE
	var frame := posmod(floori(beat), FRAMES)
	var look := _base_look()
	var cell: Vector3 = look.get_shader_parameter(&"cell")
	data.append_array([frame, (frame + 1) % FRAMES, beat - floorf(beat), look.get_shader_parameter(&"rise"), cell.x, cell.y, cell.z, 0.0])
	return data


func _push(delta: float) -> PackedFloat32Array:
	var none := PackedFloat32Array()
	none.resize(12)
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if delta <= 0.0 or _player == null or _player.is_ancestor_of(self):
		return none
	var feet := _player.global_position
	if feet.distance_to(global_position) > 3.0 or _player.velocity.length() < 0.2:
		return none
	var a := _to_grid(feet + Vector3(0, 0.15, 0))
	var b := _to_grid(feet + Vector3(0, 0.95, 0))
	var way := _turn().inverse() * _player.velocity * grid.y / global_basis.y.length() / pace
	return PackedFloat32Array([a.x, a.y, a.z, 0.5 * grid.y / global_basis.y.length(), b.x, b.y, b.z, 0.0, way.x, way.y, way.z, 1.0])
