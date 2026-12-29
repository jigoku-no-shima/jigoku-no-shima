## The shared chase, which also starts the changes between his phases, the fog and the whirl
extends "res://characters/enemies/boss/arena_chase_state.gd"

func enter(previous_state: State) -> void:
	actor.meet()
	super.enter(previous_state)
	if previous_state != null and previous_state.name in [&"Whirl", &"Leap", &"Fog"]:
		_wait = actor.space_wait()

func physics_update(delta: float) -> void:
	if actor.get_player() != null and not actor.player_gone():
		if actor.wants_shift():
			state_machine.change_state(&"Shift")
			return
		var special: StringName = actor.next_special() if _wait <= 0.0 else &""
		if special != &"":
			state_machine.change_state(special)
			return
	super.physics_update(delta)
