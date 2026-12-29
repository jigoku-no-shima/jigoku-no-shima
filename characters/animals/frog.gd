extends Animal

const SpotSound := preload("res://systems/audio/spot_sound.gd")
const RUSTLE_SOUND := preload("res://assets/sfx/player/step_grass.tres")
enum Mode { REST, HOP, PLOP }

const HOP_TIME := 0.46
const HOP_HEIGHT := 0.24
const LEAP := 0.95
const STEP := 0.42
const LOOK_FOR_WATER := 4.0
const TURNS := 12
const RING_TIME := 1.1
const RING_WIDE := 1.1
const SLIP_TIME := 0.22
const SLIP_DOWN := 0.2
const SLIP_SMALL := 0.5

@export var hops_away := Vector2i(2, 4)

var _mode: Mode = Mode.REST
var _clock: float = 0.0
var _air: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _hops: int = 0
var _fear: Vector3 = Vector3.ZERO
var _slip: Tween

@onready var _splash: GPUParticles3D = $Splash
@onready var _ring: MeshInstance3D = $Ring


func _ready() -> void:
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func settle(home: Transform3D) -> void:
	super(home)
	_ring.hide()
	if _slip != null:
		_slip.kill()
	$Model.position = Vector3.ZERO
	$Model.show()
	_hops = 0
	_rest()


func scare(from: Vector3, _motion: Vector3) -> void:
	if gone or _mode == Mode.PLOP:
		return
	_fear = from
	if _hops > 0:
		return
	_hops = randi_range(hops_away.x, hops_away.y)
	if _mode == Mode.REST:
		_clock = randf_range(0.0, 0.18)


func is_busy() -> bool:
	return not gone and (_mode != Mode.REST or _hops > 0)


func _process(delta: float) -> void:
	_clock -= delta
	if _mode == Mode.HOP:
		_fly(delta)
	elif _clock <= 0.0:
		if _mode == Mode.PLOP:
			vanish()
		elif _hops > 0:
			_leap()
		else:
			_fidget()


func _rest() -> void:
	_mode = Mode.REST
	_clock = randf_range(0.8, 3.0)
	anim.play(&"idle", 0.1)


func _fidget() -> void:
	var pick := randf()
	if pick < 0.2 and perch == null:
		var step := _spot_near(rotation.y + randf_range(-1.2, 1.2), STEP)
		if spot.is_inside(step) and spot.is_dry(step):
			_hop_to(step)
			return
	var clip: StringName = &"croak" if pick < 0.6 else &"blink"
	anim.play(clip, 0.08)
	_clock = anim.current_animation_length + randf_range(0.6, 3.2)
	anim.queue(&"idle")


func _leap() -> void:
	_hops -= 1
	perch = null
	var away := global_position - _fear
	var best := atan2(-away.x, -away.z)
	var nearest := LOOK_FOR_WATER
	for turn in TURNS:
		var yaw := best + TAU * turn / TURNS
		if absf(angle_difference(best, yaw)) > PI * 0.6:
			continue
		for i in range(1, 5):
			var at := _spot_near(yaw, LEAP * i)
			if LEAP * i < nearest and spot.can_vanish(at):
				nearest = LEAP * i
				away = at - global_position
	var to := _spot_near(atan2(-away.x, -away.z) + (0.0 if nearest < LOOK_FOR_WATER else randf_range(-0.4, 0.4)), LEAP)
	if not spot.is_clear(global_position + Vector3.UP * 0.2, to + Vector3.UP * 0.2):
		to = _spot_near(rotation.y + PI * 0.5, STEP)
	_hop_to(to)


func _spot_near(yaw: float, far: float) -> Vector3:
	var at := global_position + Basis(Vector3.UP, yaw) * Vector3.FORWARD * far
	at.y = spot.surface(at)
	return at


func _hop_to(to: Vector3) -> void:
	_mode = Mode.HOP
	_air = 0.0
	_from = global_position
	_to = to
	rotation.y = atan2(_from.x - to.x, _from.z - to.z)
	anim.clear_queue()
	anim.play(&"hop", 0.04, anim.get_animation(&"hop").length / HOP_TIME)


func _fly(delta: float) -> void:
	_air = minf(_air + delta / HOP_TIME, 1.0)
	var lift := smoothstep(0.12, 0.85, _air)
	global_position = _from.lerp(_to, lift) + Vector3.UP * HOP_HEIGHT * 4.0 * lift * (1.0 - lift)
	if _air < 1.0:
		return
	if spot.can_vanish(_to):
		_plop()
	else:
		_rest()
		_clock = 0.06 if _hops > 0 else _clock


func _plop() -> void:
	_mode = Mode.PLOP
	_clock = RING_TIME
	_hops = 0
	var hidden: bool = spot.is_covered(_to)
	if hidden:
		_slip_away()
	else:
		$Model.hide()
		_splash.restart()
	_ring.show()
	_ring.scale = Vector3.ONE * 0.15
	_ring.transparency = 0.0
	var spread := create_tween().set_parallel()
	spread.tween_property(_ring, ^"scale", Vector3.ONE * RING_WIDE * (SLIP_SMALL if hidden else 1.0), RING_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	spread.tween_property(_ring, ^"transparency", 1.0, RING_TIME)


func _slip_away() -> void:
	get_tree().call_group(&"plant_push", &"rustle", _to)
	SpotSound.play_at(spot, RUSTLE_SOUND, _to, 12.0, -10.0)
	_slip = create_tween()
	_slip.tween_property($Model, ^"position:y", -SLIP_DOWN, SLIP_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_slip.tween_callback($Model.hide)
