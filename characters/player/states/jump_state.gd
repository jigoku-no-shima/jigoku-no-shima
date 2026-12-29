extends State
	
func enter(_previous_state: State) -> void:
	actor.velocity.y = actor.jump_velocity()
	actor.play_jump_sound()
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var air_speed : float = actor.run_speed() if actor.wants_run() and actor.stats.current_stamina > 0.0 else actor.walk_speed()
	actor.apply_movement(actor.get_move_direction(), air_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	
	if actor.velocity.y <= 0.0:
		state_machine.change_state(&"Fall")
