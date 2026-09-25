extends State

var _patience: float = 0.0

func enter(_previous_state: State) -> void:
	_patience = actor.approach_patience

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)

	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Return")
		return

	var distance: float = actor.distance_to_player()

	if not actor.following:
		_patience -= delta
		var dropped_it: bool = not actor.player_has_wanted_item()
		var walked_off: bool = distance > actor.track_range * 1.5
		if dropped_it or walked_off or _patience <= 0.0:
			actor.give_up_approach()
			return

	var hold_distance: float = actor.follow_distance if actor.following else actor.stop_distance

	if distance <= hold_distance:
		actor.stop_moving()
		actor.look_at_player()
	else:
		actor.move_toward_point(player.global_position, actor.move_speed)

	actor.move_and_slide()
