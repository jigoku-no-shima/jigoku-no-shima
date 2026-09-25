extends State

var _wait_timer: float = 0.0
var _wander_target: Vector3
var _has_wander_target: bool = false
var _stuck_time: float = 0.0

func enter(_previous_state: State) -> void:
	_has_wander_target = false
	_stuck_time = 0.0

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)

	if actor.wants_to_approach():
		state_machine.change_state(&"Chase")
		return

	if actor.notice_player_range > 0.0 and actor.distance_to_player() <= actor.notice_player_range:
		actor.stop_moving()
		actor.look_at_player()
		actor.move_and_slide()
		return

	if not actor.waypoints.is_empty():
		_patrol(delta)
	elif actor.wander_radius > 0.0:
		_wander(delta)
	else:
		_stand()

	actor.move_and_slide()

func _patrol(delta: float) -> void:
	if _wait_timer > 0.0:
		_wait_timer -= delta
		actor.stop_moving()
		return
	var target: Node3D = actor.waypoints[actor.waypoint_index % actor.waypoints.size()]
	if actor.horizontal_distance_to(target.global_position) <= actor.waypoint_reach_distance:
		actor.waypoint_index += 1
		_wait_timer = actor.idle_duration
		target = actor.waypoints[actor.waypoint_index % actor.waypoints.size()]
	actor.move_toward_point(target.global_position, actor.move_speed)

func _wander(delta: float) -> void:
	if _wait_timer > 0.0:
		_wait_timer -= delta
		actor.stop_moving()
		return

	if not _has_wander_target:
		var angle: float = randf() * TAU
		var radius: float = sqrt(randf()) * actor.wander_radius
		_wander_target = actor.home_position + Vector3(cos(angle), 0.0, sin(angle)) * radius
		_has_wander_target = true
		_stuck_time = 0.0

	actor.move_toward_point(_wander_target, actor.move_speed)

	var real_velocity: Vector3 = actor.get_real_velocity()
	var flat_speed: float = Vector2(real_velocity.x, real_velocity.z).length()
	if flat_speed < actor.move_speed * 0.2:
		_stuck_time += delta
	else:
		_stuck_time = 0.0

	if actor.horizontal_distance_to(_wander_target) <= actor.waypoint_reach_distance or _stuck_time > 1.0:
		_has_wander_target = false
		_wait_timer = randf_range(actor.wander_pause.x, actor.wander_pause.y)

func _stand() -> void:
	if actor.horizontal_distance_to(actor.home_position) > actor.waypoint_reach_distance:
		actor.move_toward_point(actor.home_position, actor.move_speed)
	else:
		actor.stop_moving()
		actor.face_home_direction()
