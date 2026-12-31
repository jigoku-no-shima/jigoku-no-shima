extends "res://dev/test/combat_yard.gd"

const BREAKS: Array[Array] = [
	[GOZU, 1, &"Attack", 1.1], [GOZU, 2, &"Attack", 1.1], [GOZU, 1, &"Charge", 1.6], [MEZU, 1, &"Attack", 1.1], [MEZU, 1, &"Charge", 1.6],
	[MEZU, 2, &"Attack", 1.1], [MEZU, 2, &"Fog", 1.6], [CEDAR, 1, &"Attack", 0.6], [CEDAR, 2, &"Attack", 0.6], [ENMA, 2, &"Attack", 1.2],
	[ENMA, 2, &"Leap", 1.1], [ENMA, 2, &"Move", 0.6], [GIANT, 1, &"Attack", 0.6], [GIANT, 1, &"Lash", 1.0], [GIANT, 2, &"Attack", 0.6]]


func _own_attacks(boss: Boss, state: StringName) -> Array:
	if state == &"Move":
		return [&"verdict"]
	if state != &"Attack":
		return [null]
	if boss is CedarBoss:
		return (boss as CedarBoss).NEAR_ATTACKS[boss.get(&"phase") - 1] + (boss as CedarBoss).FAR_ATTACKS[boss.get(&"phase") - 1]
	return boss.get(&"attacks").filter(func(attack: BossAttack) -> bool: return not boss is AkanameGiant or attack.phase != GiantAttack.Phase.BROKEN)


func test_he_breaks_off_when_a_change_is_due(case: Array = use_parameters(BREAKS)) -> void:
	var boss: Variant = await _begin(case[0], Vector3(0, 0.05, 4), CEDAR_WAKES if case[0] == CEDAR else ENMA_WAKES if case[0] == ENMA else {})
	var due: float = boss.get(&"phase_two_health" if case[1] == 1 else &"phase_three_health") - 1.0
	var longest := 0.0
	for attack: Variant in _own_attacks(boss, case[2]):
		for at: float in [0.1, 0.7, 1.5]:
			_player.global_position = Vector3(0, 0.05, 4)
			_player.stats.set_current(9999.0, 100.0)
			boss.global_position = Vector3(0, 0.05, 0)
			boss.rotation.y = PI
			boss.stats.heal(9999.0)
			boss.state_machine.change_state(&"Idle")
			if boss.phase != case[1]:
				if boss.has_method(&"enter_phase"):
					boss.enter_phase(case[1])
				elif boss.has_method(&"begin_phase"):
					boss.begin_phase(case[1])
				else:
					boss.phase = case[1]
			if case[2] == &"Move":
				boss.move = attack
			elif attack != null:
				boss.use_attack(attack)
			boss.state_machine.change_state(case[2])
			await wait_physics_frames(int(at * 60.0))
			if boss.state_machine.current_state.name != case[2]:
				continue
			boss.stats.current_health = due
			var waited := 0
			while waited < 150 and not (boss.state_machine.current_state.name in [&"Chase", &"Struck", &"Shift", &"Break", &"Flood", &"Wall"]):
				waited += 1
				await wait_physics_frames(1)
			longest = maxf(longest, waited / 60.0)
			assert_lte(waited / 60.0, case[3], "%s %s at %.1f" % [case[2], attack if attack is StringName else attack.anim if attack != null else "", at])
			assert_false(boss.hitbox.monitoring and waited > 0 and boss.state_machine.current_state.name == &"Shift", "nothing left that hits")
			boss.stats.heal(9999.0)
			await wait_physics_frames(2)
	gut.p("BREAK %s phase %d %s longest %.2f s" % [boss.name, case[1], case[2], longest])
