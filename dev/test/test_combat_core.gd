extends "res://dev/test/combat_yard.gd"


func test_the_last_blow_plays_live_and_the_scene_follows(kind: PackedScene = use_parameters([GOZU, MEZU, CEDAR, GIANT])) -> void:
	var boss := await _begin(kind, Vector3(0, 0.05, 1.6))
	var film: Cutscene = CUTSCENE.instantiate()
	_root.add_child(film)
	_hold(boss)
	boss.hurtbox.ignores_hits = false
	boss.stats.current_health = 1.0
	_player.armature.rotation.y = _player.yaw_toward(boss.global_position)
	var stood := _player.global_position
	_player.state_machine.change_state(&"Attack")
	await wait_physics_frames(2)
	boss.stats.take_damage(5.0)
	assert_lt(Engine.time_scale, 0.5, "time drags")
	assert_true(boss.anim_player.current_animation.begins_with("stun"), "he reels")
	assert_false(film.is_playing())
	var live := 0.0
	while not film.is_playing() and live < 3.0:
		assert_lt(_player.global_position.distance_to(stood), 1.5, "he stays where he stood")
		live += get_process_delta_time()
		await get_tree().process_frame
	assert_between(live, 0.7, 1.8, "seconds of it")
	assert_eq(Engine.time_scale, 1.0)
	for trail: SlashTrail in [_player.slash_effect.trail, _player.slash_effect.left_trail]:
		assert_false(trail.visible, "no slash hangs in the scene")
	film._skipped = true
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not film.is_playing(), 4.0))


func test_a_quit_in_the_last_blow_gives_time_back() -> void:
	var boss := await _begin(GOZU)
	_root.add_child(CUTSCENE.instantiate())
	boss.stats.take_damage(99999.0)
	await get_tree().process_frame
	assert_lt(Engine.time_scale, 1.0)
	_root.free()
	assert_eq(Engine.time_scale, 1.0)
	assert_true(Missions.is_processing())


func test_dying_in_the_last_blow_gives_no_scene() -> void:
	var boss := await _begin(GOZU)
	var film: Cutscene = CUTSCENE.instantiate()
	_root.add_child(film)
	boss.stats.take_damage(99999.0)
	await wait_physics_frames(3)
	_player.stats.take_damage(99999.0)
	assert_false(await Fixtures.wait_for(get_tree(), film.is_playing, 2.5))
	assert_true(Missions.is_processing())


func test_a_hit_buys_a_moment_and_a_bite_does_not() -> void:
	var boss := await _begin(GOZU)
	_hold(boss)
	boss.state_machine.current_state = boss.state_machine.get_node(^"Chase")
	_player.stats.set_current(100.0, 100.0)
	_player.hurtbox.take_hit(6.0, Vector3.ZERO, true)
	_player.hurtbox.take_hit(20.0, Vector3.ZERO, true)
	assert_eq(_player.stats.current_health, 74.0, "a bite spares nobody")
	_player.hurtbox.take_hit(20.0, Vector3.ZERO, true)
	assert_eq(_player.stats.current_health, 74.0, "the hit does")
	await wait_physics_frames(ceili(boss.MERCY * 60.0) + 1)
	_player.hurtbox.take_hit(20.0, Vector3.ZERO, true)
	assert_eq(_player.stats.current_health, 54.0, "but not for long")


func test_cedars_circles_never_chain() -> void:
	var cedar: CedarBoss = await _begin(CEDAR, Vector3(0, 0.05, 6), CEDAR_WAKES)
	_player.stats.set_current(9999.0, 100.0)
	cedar.use_attack(cedar.ROOT_CHASE)
	cedar.state_machine.change_state(&"Attack")
	await wait_physics_frames(180)
	assert_between(_hits.size(), 1, 2, "he stood still")
	if _hits.size() == 2:
		assert_gt(_hits[1] - _hits[0], 1.0, "time to leave")


func test_no_blow_counts_once_a_change_is_due(kind: PackedScene = use_parameters([GOZU, MEZU, CEDAR, ENMA, GIANT])) -> void:
	var boss := await _begin(kind, Vector3(0, 0.05, 6), CEDAR_WAKES if kind == CEDAR else ENMA_WAKES if kind == ENMA else {})
	if kind == GIANT:
		boss._lash_at = INF
		boss.state_machine.change_state(&"Chase")
	_hold(boss)
	await wait_physics_frames(2)
	assert_false(boss.hurtbox.ignores_hits)
	boss.stats.current_health = float(boss.get(&"phase_three_health" if kind == ENMA else &"phase_two_health")) - 1.0
	await wait_physics_frames(2)
	assert_true(boss.hurtbox.ignores_hits, "still busy with his last attack")


func test_fire_burns_where_it_was_marked() -> void:
	var enma: EnmaBoss = await _begin(ENMA, Vector3(0, 0.05, 6), ENMA_WAKES)
	_hold(enma)
	enma.warn_of_fire(0.1)
	var burning: Node3D = enma.burning
	for i in 4:
		burning.pair = -1
		burning._last_pair = i
		burning.edge_burns = true
		burning._time = burning.REST
		burning._turn_wheel()
		await wait_physics_frames(2)
		var mark: Node3D = burning._marker
		assert_almost_eq(wrapf(mark.global_rotation.y, 0.0, PI), burning.pair * PI / burning.PAIRS, 0.001)


func test_the_cage_is_marked_for_as_long_as_it_flies() -> void:
	var enma: EnmaBoss = await _begin(ENMA, Vector3(0, 0.05, 6), ENMA_WAKES)
	_hold(enma)
	enma.move = &"cage"
	enma.moves.begin()
	var strike: EnmaStrike = enma.moves._strikes[0]
	var mark: DangerMarker = strike.marker.get_child(0)
	assert_gte(mark._hit_end, strike.until)
	enma.moves.stop()


func test_nothing_from_the_third_phase_is_thrown_too_far() -> void:
	var enma: EnmaBoss = await _begin(ENMA, Vector3(0, 0.05, 10), ENMA_WAKES)
	_hold(enma)
	enma.enter_phase(3)
	_player.global_position = enma.global_position + Vector3(0, 0, 11)
	assert_eq(enma._borrowed_moves(), [] as Array[StringName])
	_player.global_position = enma.global_position + Vector3(0, 0, 5)
	assert_eq(enma._borrowed_moves().size(), 3)


func test_gozu_never_chains_a_swing_out_of_reach() -> void:
	var gozu: ArenaBoss = await _begin(GOZU, Vector3(0, 0.05, 2))
	_hold(gozu)
	gozu.rotation.y = PI
	gozu.combo_chance = 1.0
	assert_true(gozu.wants_combo(0))
	_player.global_position = gozu.global_position + Vector3(0, 0, 4.7)
	gozu._player_drift = Vector3.ZERO
	await wait_physics_frames(30)
	assert_lte(gozu.distance_to_player(), gozu.attack_range + gozu.combo_reach)
	gozu._last_attack = null
	if gozu.wants_combo(0):
		gozu.choose_combo_attack()
		assert_true(gozu._spans(gozu.current_attack, gozu.distance_to_player()))


func test_a_mark_that_follows_him_glides() -> void:
	var mark := DangerMarker.new()
	_root.add_child(mark)
	mark.show_circle(0.0, 2.0, 3.0, 3.1, false)
	var spot := Vector3.ZERO
	var before := Vector3.ZERO
	var speed := Vector3.ZERO
	for i in 90:
		spot = Vector3(4, 0, 0) if (i / 20) % 2 == 0 else Vector3(-4, 0, 0)
		var at := mark.glide_to(spot, 1.0 / 60.0)
		var now := (at - before) * 60.0
		assert_lt(now.length(), DangerMarker.GLIDE_SPEED + 0.5)
		assert_lt((now - speed).length(), 3.5, "no jerk")
		before = at
		speed = now
	for i in 260:
		mark.glide_to(spot, 1.0 / 60.0)
	assert_lt(mark.global_position.distance_to(spot), 0.02, "and arrives")


func test_boxes_wait_for_the_end_of_a_boss_fight() -> void:
	var enma: EnmaBoss = await _begin(ENMA, Vector3(0, 0.05, 6), {"active": [], "done": []})
	_hold(enma)
	Missions.load_state({"active": ["the_summit"]})
	Missions._popups.clear()
	Missions.start(&"jigoku_no_shima")
	Missions.notify("", "A box")
	enma.state_machine.current_state = enma.state_machine.get_node(^"Chase")
	await wait_physics_frames(40)
	assert_true(enma.keeps_boxes_back())
	assert_false(Fixtures.popup_shown(), "nothing covers the fight")
	enma.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	enma.stats.take_damage(99999.0)
	Missions.set_process(false)
	var kinds := Missions._popups.map(func(popup: Dictionary) -> String: return popup["speaker"])
	assert_eq(kinds.count("Mission Complete"), 1)
	assert_true(Missions._popups.all(func(popup: Dictionary) -> bool: return popup.get("mission", &"") != &"jigoku_no_shima"), "no New Mission for one that is over")
	Missions.set_process(true)
	Missions._popups.clear()


func _jump_at(when: float, elapsed: Callable) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return elapsed.call() >= when, 4.0))
	_player.state_machine.change_state(&"Jump")


func test_stomps_can_be_jumped(case: Array = use_parameters([[CEDAR, 0.15], [CEDAR, 0.45], [ENMA, 0.22], [ENMA, 0.45]])) -> void:
	var boss := await _begin(case[0], Vector3(0, 0.05, 4), CEDAR_WAKES if case[0] == CEDAR else ENMA_WAKES)
	_player.stats.set_current(100.0, 100.0)
	boss.call(&"use_attack", &"attackStomp" if boss is CedarBoss else ENMA_STOMP)
	boss.state_machine.change_state(&"Attack")
	var lands: float = (boss as CedarBoss).stomp_time() if boss is CedarBoss else boss.attack_hit_start
	await _jump_at(lands - case[1], func() -> float: return float(boss.state_machine.current_state.get(&"_elapsed")))
	await wait_physics_frames(int(case[1] * 60.0) + 14)
	assert_eq(_hits.size(), 0, "jumped %.2f s before it lands" % case[1])


func test_outside_the_smaller_ring_he_can_always_walk_in(kind: PackedScene = use_parameters([CEDAR, ENMA])) -> void:
	var edge := 9.3 if kind == CEDAR else 12.2
	var boss := await _begin(kind, Vector3(0, 0.05, edge), CEDAR_WAKES if kind == CEDAR else ENMA_WAKES)
	_hold(boss)
	_player.stats.set_current(100.0, 100.0)
	if boss is CedarBoss:
		(boss as CedarBoss).grow_thorns(0.5)
	else:
		(boss as EnmaBoss).warn_of_fire(0.5)
	await wait_physics_frames(140)
	assert_gt(_hits.size(), 0, "it stings out there")
	var before := _player.global_position.z
	_player.hurtbox.last_hit_from = Vector3.ZERO
	var out := _player.global_position
	_player.armature.rotation.y = _player.yaw_toward(out * 2.0)
	var hits := _hits.size()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hits.size() > hits, 3.0))
	await wait_physics_frames(20)
	assert_lte(_player.global_position.z, before + 0.01, "each bite pushes him in, never out")
	var way := (-_player.global_position).normalized()
	hits = _hits.size()
	var steps := 0
	var ring := 7.6 if boss is CedarBoss else 10.7
	while _player.global_position.z > ring and steps < 240:
		var local := _player.global_basis.inverse() * way.rotated(Vector3.UP, -_player.spring_arm_pivot.rotation.y)
		for pair: Array in [[&"left", -local.x], [&"right", local.x], [&"forward", -local.z], [&"back", local.z]]:
			if pair[1] > 0.01:
				Input.action_press(pair[0], pair[1])
			else:
				Input.action_release(pair[0])
		steps += 1
		await wait_physics_frames(1)
	for action in [&"left", &"right", &"forward", &"back"]:
		Input.action_release(action)
	assert_lt(steps, 120, "walked in within two seconds")
	assert_lte(_hits.size() - hits, 2)
	gut.p("%s: %d steps, %d bites on the way" % [boss.name, steps, _hits.size() - hits])
