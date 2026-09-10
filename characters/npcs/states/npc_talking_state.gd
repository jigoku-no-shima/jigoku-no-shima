extends State

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.look_at_player()
	actor.move_and_slide()
