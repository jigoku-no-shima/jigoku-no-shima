extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var direction : Vector3 = actor.get_move_direction()
	var air_speed : float = actor.run_speed() if Input.is_action_pressed("run") else actor.walk_speed()
	actor.apply_movement(direction, air_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	
	if actor.is_on_floor():
		if direction == Vector3.ZERO:
			state_machine.change_state(&"Idle")
		elif Input.is_action_pressed("run"):
			state_machine.change_state(&"Run")
		else:
			state_machine.change_state(&"Walk")
