extends State

var _wait_timer: float = 0.0
var _index: int = 0

func enter(_previous_state: State) -> void:
	_wait_timer = actor.idle_duration

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	
	if actor.distance_to_player() <= actor.track_range:
		state_machine.change_state(&"Chase")
		return
	
	if actor.waypoints.is_empty():
		actor.stop_moving()
		actor.move_and_slide()
		return
	
	var target: Node3D = actor.waypoints[_index % actor.waypoints.size()]
	
	if _wait_timer > 0.0:
		_wait_timer -= delta
		actor.stop_moving()
	else:
		actor.move_toward_point(target.global_position, actor.move_speed)
		if actor.horizontal_distance_to(target.global_position) <= actor.waypoint_reach_distance:
			_index += 1
			_wait_timer = actor.idle_duration
			
	actor.move_and_slide()
