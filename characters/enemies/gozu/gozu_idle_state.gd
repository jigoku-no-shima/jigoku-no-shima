extends "res://characters/enemies/states/enemy_idle_state.gd"

func physics_update(delta: float) -> void:
	if not actor.keeps_rounds():
		super.physics_update(delta)
		return
	actor.apply_gravity(delta)
	actor.rounds.step(delta)
	if actor.can_notice_target():
		state_machine.change_state(&"Alert")
