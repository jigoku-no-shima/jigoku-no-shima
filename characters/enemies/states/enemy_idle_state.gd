extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	
	if actor.distance_to_player() <= actor.aggro_range:
		state_machine.change_state(&"Chase")
