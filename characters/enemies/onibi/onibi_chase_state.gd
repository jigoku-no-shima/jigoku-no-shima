extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Idle")
		return
	if actor.player_calms_enemies():
		actor.give_up_chase()
		return
	var distance: float = actor.distance_to_player()
	if distance > actor.aggro_range or actor.is_player_safe() or actor.is_far_from_home():
		actor.give_up_chase()
		return
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED)
	var sees: bool = actor.can_see_player()
	if distance < actor.keep_min:
		actor.move_toward_point(actor.away_point(player.global_position), speed)
	elif distance > actor.keep_max or not sees:
		actor.move_toward_point(player.global_position, speed)
	else:
		actor.stop_moving()
		actor.face_toward(player.global_position)
	actor.move_and_slide()
	if sees and distance >= actor.keep_min and distance <= actor.keep_max:
		state_machine.change_state(&"Attack")
