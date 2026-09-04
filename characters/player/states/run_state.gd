extends State

func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	var direction := player.get_move_direction()
	player.apply_movement(direction, player.run_speed)
	player.update_run_blend()
	player.move_and_slide()
	
	if not player.is_on_floor():
		state_machine.change_state(&"Fall")
	elif Input.is_action_just_pressed("jump"):
		state_machine.change_state(&"Jump")
	elif Input.is_action_just_pressed("attack"):
		state_machine.change_state(&"Attack")
	elif direction == Vector3.ZERO:
		state_machine.change_state(&"Idle")
	elif not Input.is_action_pressed("run"):
		state_machine.change_state(&"Walk")
