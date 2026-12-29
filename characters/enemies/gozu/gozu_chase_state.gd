extends "res://characters/enemies/boss/arena_chase_state.gd"

const ROOM_TO_POUND := 0.4

func physics_update(delta: float) -> void:
	if actor.wants_shift() and actor.get_player() != null and not actor.player_gone():
		state_machine.change_state(&"Shift")
		return
	if _wait <= 0.0 and actor.needs_room_to_pound():
		_wait = ROOM_TO_POUND
		_backing = true
	super.physics_update(delta)

func _give_room(player: Node3D, distance: float, delta: float) -> void:
	super._give_room(player, 0.0 if actor.needs_room_to_pound() else distance, delta)
