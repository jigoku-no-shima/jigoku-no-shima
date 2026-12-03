## Chases the player around the arena, and walks home once they leave it
extends State

func enter(_previous_state: State) -> void:
	actor.play_anim(&"run", 0.15, actor.run_anim_speed)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or not actor.player_in_arena():
		actor.give_up_chase()
		return
	actor.move_toward_point(player.global_position, actor.stats.get_stat(StatNames.MOVE_SPEED))
	actor.move_and_slide()

	if actor.distance_to_player() <= actor.attack_range:
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
