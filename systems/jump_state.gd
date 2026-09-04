extends State
	
func enter(_previous_state: State) -> void:
	player.velocity.y = player.jump_velocity
	
func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	var air_speed := player.run_speed if Input.is_action_pressed("run") else player.walk_speed
	player.apply_movement(player.get_move_direction(), air_speed)
	player.update_run_blend()
	player.move_and_slide()
	
	if player.velocity.y <= 0.0:
		state_machine.change_state(&"Fall")
