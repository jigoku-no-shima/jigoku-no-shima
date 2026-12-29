extends "res://characters/enemies/boss/arena_chase_state.gd"

func enter(previous_state: State) -> void:
	super.enter(previous_state)
	if actor.is_seated():
		actor.play_anim(&"sit", 0.25)

func physics_update(delta: float) -> void:
	if actor.get_player() == null or actor.player_gone():
		actor.give_up_chase()
		return
	if actor.wants_shift():
		state_machine.change_state(&"Shift")
		return
	if actor.is_seated():
		actor.velocity = Vector3.ZERO
		if actor.can_move():
			actor.choose_seat_move()
			state_machine.change_state(&"Move")
		return
	if actor.wants_move(delta):
		actor.choose_move()
		state_machine.change_state(&"Move")
		return
	super.physics_update(delta)
