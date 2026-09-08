extends State

func physics_update(delta: float) -> void:
	if not actor.is_on_floor():
		actor.velocity += actor.get_gravity() * delta
	actor.move_and_slide()
