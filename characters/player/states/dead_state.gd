extends State

const SLOW_SCALE := 0.3
const SLOW_HOLD := 0.35
const SLOW_EASE := 0.5
const FALL_AT := 0.41

var _time_left: float = 0.0
var _pop_left: float = 0.0
var _fall_left: float = 0.0
var _popped: bool = false
var _slow: bool = false
var _slow_time: float = 0.0
var _full_speed: float = 1.0

func _ready() -> void:
	set_process(false)

func enter(_previous_state: State) -> void:
	_time_left = actor.death_linger
	_pop_left = actor.death_pop_delay
	_popped = false
	_fall_left = FALL_AT
	actor.velocity = Vector3.ZERO
	_start_slow()
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(Vector3.ZERO, actor.walk_speed())
	actor.move_and_slide()
	if _fall_left > 0.0:
		_fall_left -= delta
		if _fall_left <= 0.0:
			actor.play_fall_sound()
	if not _popped:
		_pop_left -= delta
		if _pop_left <= 0.0:
			_pop()
	_time_left -= delta
	
	if _can_respawn():
		actor.respawn()
		state_machine.change_state(&"Idle")

func _process(delta: float) -> void:
	_slow_time += delta * _full_speed / Engine.time_scale
	if _slow_time >= SLOW_HOLD + SLOW_EASE:
		_end_slow()
		return
	Engine.time_scale = _full_speed * lerpf(SLOW_SCALE, 1.0, smoothstep(SLOW_HOLD, SLOW_HOLD + SLOW_EASE, _slow_time))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_end_slow()

func _exit_tree() -> void:
	_end_slow()

func _start_slow() -> void:
	_slow = true
	_slow_time = 0.0
	_full_speed = maxf(Engine.time_scale, 1.0)
	Engine.time_scale = _full_speed * SLOW_SCALE
	set_process(true)

func _end_slow() -> void:
	set_process(false)
	if _slow:
		_slow = false
		Engine.time_scale = _full_speed

func exit() -> void:
	_end_slow()
	actor.armature.visible = true
	actor.armature.scale = Vector3.ONE * 0.01
	var tween := actor.create_tween()
	tween.tween_property(actor.armature, "scale", Vector3.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _pop() -> void:
	_popped = true
	actor.armature.visible = false
	DeathBurst.spawn(actor.get_parent(), actor.global_position + Vector3.UP * 0.5)

func _can_respawn() -> bool:
	var screen := get_tree().get_first_node_in_group(&"death_screen")
	if screen == null:
		return _time_left <= 0.0
	return screen.covered
