extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.return_timeout
	actor.hitbox.deactivate()
	actor.play_anim(&"run", 0.15, actor.run_anim_speed)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.walk_toward(actor.home_position, actor.stats.get_stat(StatNames.MOVE_SPEED))
	actor.move_and_slide()
	_time_left -= delta

	if actor.should_turn_back():
		state_machine.change_state(&"Chase")
		return

	var arrived: bool = actor.horizontal_distance_to(actor.home_position) <= actor.waypoint_reach_distance
	if arrived or _time_left <= 0.0:
		if not arrived:
			actor.global_position = actor.home_position
			actor.reset_physics_interpolation()
			actor.velocity = Vector3.ZERO
		if actor.heal_on_return:
			actor.stats.heal(actor.stats.get_stat(StatNames.MAX_HEALTH))
		state_machine.change_state(&"Idle")
