## Chases the player around the arena, and resets to its spawn once they have been out of it
## for the boss's leave_grace
extends State

func enter(_previous_state: State) -> void:
	actor.play_anim(&"run", 0.15, actor.run_anim_speed)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	actor.move_toward_point(player.global_position, actor.stats.get_stat(StatNames.MOVE_SPEED))
	actor.move_and_slide()

	if actor.distance_to_player() <= actor.attack_range:
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
