extends State

var _target: Vector3
var _target_index: int = -1

func enter(_previous_state: State) -> void:
	if not actor.waypoints.is_empty():
		_target_index = actor.nearest_waypoint_index()
		_target = actor.waypoints[_target_index].global_position
	elif actor.wander_radius > 0.0 and actor.horizontal_distance_to(actor.home_position) <= actor.wander_radius:
		_target_index = -1
		_target = actor.global_position
	else:
		_target_index = -1
		_target = actor.home_position

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)

	if actor.wants_to_approach():
		state_machine.change_state(&"Chase")
		return

	if actor.horizontal_distance_to(_target) <= actor.waypoint_reach_distance:
		if _target_index >= 0:
			actor.waypoint_index = _target_index
		state_machine.change_state(&"Idle")
		return

	actor.move_toward_point(_target, actor.move_speed)
	actor.move_and_slide()
