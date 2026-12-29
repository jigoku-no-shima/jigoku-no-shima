extends Animal

const Spot := preload("res://systems/audio/spot_sound.gd")
const DIG_SOUND := preload("res://assets/sfx/life/crab_dig.tres")

enum Mode { REST, WALK, RUN, DIG, BURIED, RISE }

const TOO_CLOSE := 1.8
const BUMPER := 0.3
const FEELER := 0.15
const DODGE_ANGLE := 1.2
const DIG_CHANCE := 0.22
const DIG_CALM := 0.75
const DIG_SCARED := 1.4
const SHORT_NAP := Vector2(3.0, 7.0)
const HEAP_TIME := 5.0

@export var walk_speed: float = 0.6
@export var run_speed: float = 3.8
@export var buried_time := Vector2(8.0, 16.0)

var _mode: Mode = Mode.REST
var _clock: float = 0.0
var _way: Vector3 = Vector3.ZERO
var _nap: Vector2 = Vector2.ZERO
var _heap_size: Tween

@onready var _sand: GPUParticles3D = $Digging/Sand
@onready var _puff: GPUParticles3D = $Digging/Puff
@onready var _heap: MeshInstance3D = $Digging/Heap


func settle(home: Transform3D) -> void:
	super(home)
	_stand(home.basis.get_euler().y)
	_rest()


func scare(from: Vector3, motion: Vector3) -> void:
	if gone:
		return
	if _mode == Mode.BURIED:
		_clock = maxf(_clock, buried_time.x)
	elif _mode == Mode.RISE:
		_dig()
	elif _mode == Mode.REST or _mode == Mode.WALK:
		if global_position.distance_to(from) < TOO_CLOSE:
			_dig()
		else:
			_go(_dodge_yaw(from, motion), run_speed, randf_range(0.5, 0.9), Mode.RUN)


func is_busy() -> bool:
	return not gone and (_mode == Mode.RUN or _mode == Mode.DIG)


func _process(delta: float) -> void:
	_clock -= delta
	if _mode == Mode.WALK or _mode == Mode.RUN:
		_move(delta)
	if _clock > 0.0:
		return
	match _mode:
		Mode.REST:
			_fidget()
		Mode.WALK:
			_rest()
		Mode.RUN:
			_dig()
		Mode.DIG:
			_mode = Mode.BURIED
			_clock = randf_range(_nap.x, _nap.y)
			hide()
		Mode.BURIED:
			_rise()
		Mode.RISE:
			_rest()


func _rest() -> void:
	_mode = Mode.REST
	_clock = randf_range(0.5, 2.5)
	anim.play(&"idle", 0.15)


func _fidget() -> void:
	if randf() < DIG_CHANCE:
		_dig(DIG_CALM, SHORT_NAP)
		return
	if randf() < 0.35:
		anim.play(&"wave", 0.1)
		anim.queue(&"idle")
		_clock = 1.0 + randf_range(0.5, 2.0)
		return
	var home := spot.global_position - global_position
	var yaw := randf() * TAU if spot.is_inside(global_position) else atan2(-home.x, -home.z)
	_go(yaw, walk_speed, randf_range(0.6, 2.2), Mode.WALK)


func _go(yaw: float, speed: float, time: float, mode: Mode) -> void:
	_way = Basis(Vector3.UP, yaw) * Vector3.FORWARD * speed
	var feeler := global_position + Vector3.UP * FEELER
	var end := feeler + _way * time
	end.y = spot.ground_height(end) + FEELER
	if is_nan(end.y) or not spot.is_clear(feeler, end + _way.normalized() * BUMPER):
		_way = -_way if mode == Mode.WALK else Vector3.ZERO
		time = minf(time, 0.3)
	_mode = mode
	_clock = time
	var side := yaw + PI * 0.5
	if absf(angle_difference(rotation.y, side)) > PI * 0.5:
		side -= PI
	create_tween().tween_method(_stand, rotation.y, rotation.y + angle_difference(rotation.y, side), 0.15)
	anim.play(&"walk", 0.08, 0.8 if mode == Mode.WALK else 1.8)


func _dodge_yaw(from: Vector3, motion: Vector3) -> float:
	var away := global_position - from
	var side := signf(motion.x * away.z - motion.z * away.x)
	if side == 0.0:
		side = 1.0 if randf() < 0.5 else -1.0
	return atan2(-away.x, -away.z) - side * DODGE_ANGLE


func _move(delta: float) -> void:
	var next := global_position + _way * delta
	if not spot.is_dry(next):
		_clock = 0.0
		return
	next.y = spot.ground_height(next)
	global_position = next


func _stand(yaw: float) -> void:
	var size := scale
	var up := spot.ground_normal(global_position)
	global_basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	scale = size


func _dig(pace: float = DIG_SCARED, nap: Vector2 = buried_time) -> void:
	_mode = Mode.DIG
	_nap = nap
	anim.play(&"dig", 0.05, pace)
	_clock = anim.current_animation_length / pace
	_throw_sand()


func _throw_sand() -> void:
	Spot.play_at(self, DIG_SOUND, global_position, 12.0)
	_sand.global_position = global_position
	_puff.global_position = global_position + Vector3.UP * 0.05
	_sand.restart()
	_puff.restart()
	_heap.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, spot.ground_normal(global_position))).scaled(Vector3.ONE * 0.2), global_position)
	_heap.show()
	if _heap_size != null:
		_heap_size.kill()
	_heap_size = create_tween()
	_heap_size.tween_property(_heap, ^"scale", Vector3.ONE, 0.5)
	_heap_size.tween_interval(HEAP_TIME)
	_heap_size.tween_property(_heap, ^"scale", Vector3(1.3, 0.02, 1.3), 2.5)
	_heap_size.tween_callback(_heap.hide)


func _rise() -> void:
	_mode = Mode.RISE
	show()
	anim.play_backwards(&"dig")
	_clock = anim.current_animation_length
	_throw_sand()
