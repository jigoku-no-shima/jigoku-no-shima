extends State

var _index: int = 0

func enter(_previous_state: State) -> void:
	actor.play_anim(&"walk")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	
	if actor.waypoints.is_empty():
		state_machine.change_state(&"Idle")
		return
		
	var target: Node3D = actor.waypoints[_index % actor.waypoints.size()]
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED)
	actor.move_toward_point(target.global_position, speed)
	actor.move_and_slide()
	
	if actor.distance_to_player() <= actor.aggro_range:
		state_machine.change_state(&"Chase")
	elif actor.horizontal_distance_to(target.global_position) <= actor.waypoint_reach_distance:
		_index += 1
		state_machine.change_state(&"Idle")
	
