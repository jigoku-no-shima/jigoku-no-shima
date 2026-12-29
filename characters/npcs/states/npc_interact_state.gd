extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.interact_duration

func exit() -> void:
	if _time_left > 0.0:
		actor.break_off_talk()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.look_at_player()
	actor.move_and_slide()
	_time_left -= delta
	
	if _time_left <= 0.0:
		actor.begin_talking()
