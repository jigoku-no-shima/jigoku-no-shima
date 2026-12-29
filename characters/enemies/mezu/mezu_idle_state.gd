## Outside a fight he kneels at his first spot, sharpens the spear with long strokes, tests the edge
## with his thumb, wipes it and gets up. Then he walks his post to the second spot, watches and comes back.
## Without a post he just stands, like any other enemy
extends "res://characters/enemies/states/enemy_idle_state.gd"

const POST_SPEED := 1.25
const WORK: Array[StringName] = [&"kneel", &"sharpen", &"edge", &"wipe", &"rise"]
const TIMES: Array[float] = [3.4, 8.0, 5.6, 5.4, 2.3]
const SHARPENS := 1
const BLENDS: Array[float] = [0.3, 0.3, 0.1, 0.1, 0.1]
const TURNED := 0.12
const TURNS_FROM := 45.0
const RISEN_HALF := 0.7
const WATCH := 3.5

var _spot: int = 0
var _step: int = 0
var _left: float = 0.0
var _walks: bool = false
var _turns: bool = false
var _rises: float = 0.0

func enter(previous_state: State) -> void:
	super.enter(previous_state)
	_walks = false
	_turns = false
	_rises = 0.0
	if actor.has_post():
		_spot = 0
		_work(SHARPENS)

func start_over() -> void:
	_rises = 0.0
	_spot = 0
	_work(SHARPENS)

## Goes on with what he was doing before his scene was called off
func take_up() -> void:
	if _walks or _turns:
		_walk()
	elif _spot == 1:
		_watch()
	else:
		_work(SHARPENS)

func finish_up() -> void:
	_step = WORK.size() - 1
	_left = 0.0

func _work(step: int) -> void:
	_walks = false
	_turns = false
	_step = step
	_left = TIMES[step]
	actor.play_anim(WORK[step], BLENDS[step])

func _watch() -> void:
	_turns = false
	_left = WATCH
	actor.play_anim(&"idle", 0.35)

func _walk() -> void:
	actor.play_anim(&"walk", 0.35, POST_SPEED / actor.walk_feet_speed)

func physics_update(delta: float) -> void:
	if _rises > 0.0:
		_rise(delta)
		return
	if not actor.has_post():
		super.physics_update(delta)
		return
	actor.apply_gravity(delta)
	var facing: Vector3 = actor.global_position - actor.post_spot(_spot).basis.z
	if _walks:
		var goal: Vector3 = actor.post_spot(_spot).origin
		var pace := POST_SPEED if actor._angle_to(goal) < TURNS_FROM else 0.0
		actor.velocity.x = lerpf(actor.velocity.x, (goal - actor.global_position).normalized().x * pace, 0.1)
		actor.velocity.z = lerpf(actor.velocity.z, (goal - actor.global_position).normalized().z * pace, 0.1)
		actor.turn_toward(goal, 150.0, delta)
		if actor.horizontal_distance_to(goal) < 0.3:
			_walks = false
			_turns = true
	elif _turns:
		actor.stop_moving()
		actor.turn_toward(facing, 120.0, delta)
		if absf(angle_difference(actor.rotation.y, actor.post_spot(_spot).basis.get_euler().y)) < TURNED:
			if _spot == 1:
				_watch()
			else:
				_work(0)
	else:
		actor.stop_moving()
		actor.turn_toward(facing, 60.0, delta)
		_left -= delta
		if _left <= 0.0:
			_next()
	actor.move_and_slide()
	if actor.can_notice_target():
		_rises = actor.get_up() if actor._is_down() else 0.0
		if _rises <= 0.0:
			state_machine.change_state(&"Alert")

## A fight whose scene he already had: stone away and up before he comes
func _rise(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	_rises -= delta
	if _rises < RISEN_HALF and actor.get_player() != null:
		actor.turn_toward(actor.get_player().global_position, 150.0, delta)
	actor.move_and_slide()
	if _rises > 0.0:
		return
	if actor.can_notice_target():
		state_machine.change_state(&"Alert")
	else:
		_work(0)

func _next() -> void:
	if _spot == 0 and _step < WORK.size() - 1:
		_work(_step + 1)
	else:
		_spot = 1 - _spot
		_walks = true
		_walk()
