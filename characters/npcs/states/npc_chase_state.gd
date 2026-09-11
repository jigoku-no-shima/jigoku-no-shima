extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	
	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Idle")
		return
	
	var distance: float = actor.distance_to_player()
	if not actor.following and distance > actor.track_range:
		state_machine.change_state(&"Idle")
		return
	
	var hold_distance: float = actor.follow_distance if actor.following else actor.stop_distance
	
	if distance <= hold_distance:
		actor.stop_moving()
		actor.look_at_player()
	else:
		actor.move_toward_point(player.global_position, actor.move_speed)
	
	actor.move_and_slide()
