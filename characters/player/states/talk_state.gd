extends State

func enter(_previous_state: State) -> void:
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0


func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(Vector3.ZERO, actor.walk_speed())
	actor.update_run_blend()
	actor.move_and_slide()
