extends State

func enter(_previous_state: State) -> void:
	actor.play_anim(&"run", 0.15, actor.run_anim_speed)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Idle")
		return
	actor.move_toward_point(player.global_position, actor.stats.get_stat(StatNames.MOVE_SPEED))
	actor.move_and_slide()

	var distance: float = actor.distance_to_player()
	if distance <= actor.attack_range:
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	elif distance <= actor.charge_range and actor.can_charge():
		state_machine.change_state(&"Charge")
	elif distance > actor.aggro_range:
		state_machine.change_state(&"Idle")
