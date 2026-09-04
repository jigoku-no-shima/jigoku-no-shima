extends State

func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	var direction := player.get_move_direction()
	var air_speed := player.run_speed if Input.is_action_pressed("run") else player.walk_speed
	player.apply_movement(direction, air_speed)
	player.update_run_blend()
	player.move_and_slide()
	
	if player.is_on_floor():
		if direction != Vector3.ZERO:
			state_machine.change_state(&"Idle")
		elif Input.is_action_just_pressed("run"):
			state_machine.change_state(&"Run")
		else:
			state_machine.change_state(&"Walk")
