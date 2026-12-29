extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.next_stun_time()
	actor.hitbox.deactivate()
	actor.play_sound(actor.stun_sound)
	if actor.has_anim(&"stun"):
		actor.play_anim(&"stun")
	else:
		actor.play_anim(&"hurt")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_time_left -= delta

	if _time_left <= 0.0:
		state_machine.change_state(&"Chase")
