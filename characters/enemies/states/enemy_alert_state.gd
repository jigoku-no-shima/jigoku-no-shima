extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.alert_duration
	actor.play_anim(&"alert")
	actor.play_sound(actor.notice_sound)
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	var target: Node3D = actor.get_target()
	if target != null:
		actor.face_toward(target.global_position)
	actor.move_and_slide()
	_time_left -= delta

	if _time_left <= 0.0:
		state_machine.change_state(&"Chase")
