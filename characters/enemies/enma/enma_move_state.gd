extends State

var _elapsed: float = 0.0

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.play_anim(actor.moves.clip(), 0.15)
	actor.moves.begin()

func physics_update(delta: float) -> void:
	if not actor.is_seated():
		actor.apply_gravity(delta)
		actor.stop_moving()
		var player: Node3D = actor.get_player()
		if player != null and actor.moves.is_turning(_elapsed):
			actor.aim_toward(actor.moves.aims_at(player.global_position), actor.moves.TURN_RATE, delta)
		actor.move_and_slide()
	_elapsed += delta
	actor.moves.update(_elapsed)
	if _elapsed >= actor.moves.length():
		state_machine.change_state(&"Chase")

func can_break_off() -> bool:
	return actor.moves.can_break_off()

func exit() -> void:
	actor.moves.stop()
	actor.rest_after_move()
