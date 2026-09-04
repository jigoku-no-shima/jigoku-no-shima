extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var direction : Vector3 = actor.get_move_direction()
	actor.apply_movement(direction, actor.walk_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	elif Input.is_action_just_pressed("jump"):
		state_machine.change_state(&"Jump")
	elif  Input.is_action_just_pressed("attack"):
		state_machine.change_state(&"Attack")
	elif direction == Vector3.ZERO:
		state_machine.change_state(&"Idle")
	elif Input.is_action_just_pressed("run"):
		state_machine.change_state(&"Run")
