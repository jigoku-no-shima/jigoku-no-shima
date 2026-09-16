extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	actor.armature.rotation.y = actor.spring_arm_pivot.rotation.y
	_time_left = 0.4
	actor.hitbox.activate()
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(Vector3.ZERO, actor.walk_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	_time_left -= delta
	
	if _time_left <= 0.0:
		state_machine.change_state(&"Idle")
	
func exit() -> void:
	actor.hitbox.deactivate()
