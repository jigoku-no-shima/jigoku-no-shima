extends State

func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var direction : Vector3 = actor.get_move_direction()
	var air_speed : float = actor.run_speed() if actor.wants_run() and actor.stats.current_stamina > 0.0 else actor.walk_speed()
	actor.apply_movement(direction, air_speed)
	actor.move_and_slide()
	
	if actor.is_on_floor():
		if direction == Vector3.ZERO:
			state_machine.change_state(&"Idle")
		elif actor.wants_run() and actor.stats.current_stamina >= actor.run_min_stamina:
			state_machine.change_state(&"Run")
		else:
			state_machine.change_state(&"Walk")
