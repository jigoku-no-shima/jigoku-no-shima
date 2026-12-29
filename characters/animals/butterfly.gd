extends Animal

enum Mode { REST, DRIFT, LEAVE }

const LEAVE_TIME := 2.5
const LOW := 0.35
const HIGH := 1.4

@export var speed: float = 0.9
@export var shy_speed: float = 2.4
@export var wing_colors: Array[Color] = [Color("f0a030"), Color("f4f0e4"), Color("6cb8e0")]

static var _wings: Dictionary[Color, Mesh] = {}

var _mode: Mode = Mode.DRIFT
var _clock: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _hurry: float = 0.0
var _bob: float = randf() * TAU


func _ready() -> void:
	var model := find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.mesh = _painted(model.mesh, wing_colors.pick_random())


static func _painted(plain: Mesh, color: Color) -> Mesh:
	if not _wings.has(color):
		var mesh := plain.duplicate() as Mesh
		var wing := mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		wing.albedo_color = color
		mesh.surface_set_material(0, wing)
		_wings[color] = mesh
	return _wings[color]


func settle(home: Transform3D) -> void:
	super(home)
	_velocity = Vector3.ZERO
	_hurry = 0.0
	if perch != null and randf() < 0.5:
		_rest()
	else:
		perch = null
		global_position.y += randf_range(LOW, HIGH)
		_drift()


func scare(from: Vector3, _motion: Vector3) -> void:
	if gone or _mode == Mode.LEAVE:
		return
	var away := global_position - from
	away.y = 0.0
	perch = null
	_drift()
	_goal = global_position + away.normalized() * 2.5 + Vector3.UP * 0.8
	_clock = 1.2
	_hurry = 1.0


func leave() -> void:
	if gone or _mode == Mode.LEAVE:
		return
	perch = null
	_drift()
	_mode = Mode.LEAVE
	_goal = global_position + Vector3(randf_range(-3.0, 3.0), 5.0, randf_range(-3.0, 3.0))
	_clock = LEAVE_TIME
	_hurry = 1.0
	_resize(1.0, 0.01, LEAVE_TIME)


func is_busy() -> bool:
	return not gone and _mode == Mode.LEAVE


func _process(delta: float) -> void:
	_clock -= delta
	if _mode == Mode.REST:
		if _clock <= 0.0:
			perch = null
			_drift()
		return
	_flutter(delta)
	if _mode == Mode.LEAVE:
		if _clock <= 0.0:
			vanish()
	elif perch != null and global_position.distance_to(_goal) < 0.06:
		_rest()
	elif perch == null and (_clock <= 0.0 or global_position.distance_to(_goal) < 0.2):
		_choose()


func _rest() -> void:
	_mode = Mode.REST
	_clock = randf_range(2.5, 7.0)
	global_position = perch.global_position
	rotation = Vector3(0.0, rotation.y, 0.0)
	anim.play(&"rest", 0.2)


func _drift() -> void:
	_mode = Mode.DRIFT
	anim.play(&"fly", 0.1, randf_range(0.9, 1.2))
	_choose()


func _choose() -> void:
	_clock = randf_range(0.9, 2.2)
	perch = spot.free_perch() if randf() < 0.3 else null
	if perch != null:
		_goal = perch.global_position
		return
	_goal = spot.global_position + Basis(Vector3.UP, randf() * TAU) * Vector3.FORWARD * spot.radius * sqrt(randf())
	var ground := spot.ground_height(_goal)
	_goal.y = (spot.global_position.y if is_nan(ground) else ground) + randf_range(LOW, HIGH)


func _flutter(delta: float) -> void:
	_hurry = maxf(_hurry - delta * 0.6, 0.0)
	_bob += delta * 9.0
	var to := _goal - global_position
	var pace := lerpf(speed, shy_speed, _hurry) * clampf(to.length() / 0.3, 0.25, 1.0)
	var wander := Vector3(sin(_bob * 0.37), sin(_bob) * 0.9, cos(_bob * 0.29)) * minf(to.length(), 0.5)
	_velocity = _velocity.lerp(to.normalized() * pace + wander, 1.0 - exp(-5.0 * delta))
	global_position += _velocity * delta
	if Vector2(_velocity.x, _velocity.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-_velocity.x, -_velocity.z), 1.0 - exp(-6.0 * delta))
