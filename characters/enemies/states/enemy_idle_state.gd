extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.idle_duration
	actor.play_anim(&"idle")
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_time_left -= delta
	
	if actor.distance_to_player() <= actor.aggro_range:
		state_machine.change_state(&"Alert")
	elif _time_left <= 0.0 and not actor.waypoints.is_empty():
		state_machine.change_state(&"Patrol")
