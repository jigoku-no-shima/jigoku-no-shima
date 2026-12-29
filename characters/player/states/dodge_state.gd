extends State

const TURN_LIMIT := deg_to_rad(60.0)

const PLANT_AT := 0.2

var _time_left: float = 0.0
var _planted: bool = false
var _way: Vector3 = Vector3.ZERO
var _turns: bool = false

func enter(_previous_state: State) -> void:
	_time_left = actor.dodge_time
	_planted = false
	_way = actor.get_move_direction()
	_turns = _way != Vector3.ZERO and absf(angle_difference(actor.armature.rotation.y, actor.yaw_toward(actor.global_position + _way))) < TURN_LIMIT
	if _way == Vector3.ZERO:
		_way = actor.armature.global_basis.z
	actor.moves.dodge(_way)
	actor.play_dodge_sound()

func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	var done: float = clampf(1.0 - (_time_left - delta * 0.5) / actor.dodge_time, 0.0, 1.0)
	var step: Vector3 = _way * actor.dodge_speed(done)
	actor.apply_gravity(delta)
	actor.velocity.x = step.x
	actor.velocity.z = step.z
	actor.turn_body(_way if _turns else Vector3.ZERO)
	actor.move_and_slide()
	_time_left -= delta
	if not _planted and _time_left <= actor.dodge_time - PLANT_AT:
		_planted = true
		if actor.is_on_floor():
			actor.play_plant_sound()

	if _time_left > 0.001:
		return
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	else:
		state_machine.change_state(&"Idle")
		actor.act_early()
