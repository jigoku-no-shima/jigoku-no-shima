extends State
	
func enter(_previous_state: State) -> void:
	actor.velocity.y = actor.jump_velocity()
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var air_speed : float = actor.run_speed() if Input.is_action_pressed("run") else actor.walk_speed()
	actor.apply_movement(actor.get_move_direction(), air_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	
	if actor.velocity.y <= 0.0:
		state_machine.change_state(&"Fall")
