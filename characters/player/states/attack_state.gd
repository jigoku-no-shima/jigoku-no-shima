extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = 0.4
	player.hitbox.activate()
	
func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.apply_movement(Vector3.ZERO, player.walk_speed)
	player.update_run_blend()
	player.move_and_slide()
	_time_left -= delta
	
	if _time_left <= 0.0:
		state_machine.change_state(&"Idle")
	
func exit() -> void:
	player.hitbox.deactivate()
