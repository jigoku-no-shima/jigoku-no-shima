extends State

var _stuck: float = 0.0

func enter(_previous_state: State) -> void:
	_stuck = 0.0

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)

	if not actor.following:
		state_machine.change_state(&"Return")
		return
	var player: Node3D = actor.get_player()
	if player == null:
		actor.stop_moving()
		actor.move_and_slide()
		return

	if actor.stagger_left > 0.0:
		actor.stagger_left -= delta
		var keep := exp(-actor.knockback_friction * delta)
		actor.velocity.x *= keep
		actor.velocity.z *= keep
		actor.move_and_slide()
		return

	var distance: float = actor.horizontal_distance_to(player.global_position)
	var climb: float = absf(player.global_position.y - actor.global_position.y)
	if distance <= actor.follow_distance:
		actor.stop_moving()
		actor.look_at_player()
		_stuck = 0.0
	else:
		var speed: float = actor.catch_up_speed if distance > actor.run_distance else actor.escort_speed
		actor.move_toward_point(player.global_position, speed)
		var real: Vector3 = actor.get_real_velocity()
		if Vector2(real.x, real.z).length() < speed * 0.25 and distance > actor.follow_distance + 1.5:
			_stuck += delta
		else:
			_stuck = 0.0
	actor.move_and_slide()

	var left_behind: bool = distance > actor.warp_distance or (climb > 2.5 and distance > 3.0 and _stuck > 0.5)
	if (left_behind or _stuck > actor.stuck_time) and player.is_on_floor():
		actor.warp_behind_player()
		_stuck = 0.0
