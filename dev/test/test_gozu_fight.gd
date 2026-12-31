extends "res://dev/test/gozu_yard.gd"


func test_every_attack_has_its_clip_and_every_phase_its_own() -> void:
	await _start()
	for i in 3:
		_gozu.enter_phase(i + 1)
		var clips: Array = _gozu.attacks.map(func(attack: BossAttack) -> StringName: return attack.anim)
		for clip: StringName in OWN_ATTACKS[i]:
			assert_true(clip in clips, clip)
		for attack in _gozu.attacks:
			assert_true(_gozu.has_anim(attack.anim), attack.anim)
			assert_gt(_gozu.anim_player.get_animation(attack.anim).length, attack.duration - 0.1, attack.anim)
			assert_gt(attack.hit_start / (attack.speed * 1.15), 0.39, "%s warns" % attack.anim)
	for clip in [&"check", &"rap", &"crash", &"count", &"idle_drag", &"walk_drag", &"run_drag", &"entrance", &"wreck", &"ignite"]:
		assert_true(_gozu.has_anim(clip), clip)


func test_the_second_phase_takes_a_cage_and_drops_the_others() -> void:
	await _start()
	await _to_phase(2)
	assert_not_null(_gozu.flail)
	assert_true(_gozu.flail.held)
	assert_true(_gozu.cages[0].down, "the nearest")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.cages[1].down, 2.0))


func test_the_chain_tears_from_cage_to_cage() -> void:
	_more_cages = [Vector3(6, 3.1, -6)]
	await _start()
	var spans: Array = _gozu._line._spans
	assert_eq(spans.size(), 2)
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not spans[0]["chain"].visible, 8.0), "tears at the cage he hauls down")
	assert_true(spans[1]["chain"].visible, "still hangs between the others")
	assert_false(_gozu.cages[1].down or _gozu.cages[2].down)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.cages[1].down, 2.0), "the next one on the chain")
	assert_false(spans[1]["chain"].visible)
	assert_false(_gozu.cages[2].down, "one after the other")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.cages[2].down, 2.5), "the last")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.camera.current, 3.0), "the hero gets his view back")
	_gozu.reset_fight()
	for span: Dictionary in spans:
		assert_true(span["chain"].visible, "strung up again")


func test_he_takes_the_cage_down_with_his_hand_round_a_bar() -> void:
	await _start()
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.flail != null, 12.0), "takes it")
	var off := 0.0
	var seen := 0
	while _gozu.flail.stage == Flail.Stage.GRIPPED:
		await get_tree().process_frame
		var flail: Node3D = _gozu.flail
		if flail.stage != Flail.Stage.GRIPPED or flail._time < Flail.CLOSE_HAND + 0.02:
			continue
		seen += 1
		off = maxf(off, flail._cage.to_global(flail._bar * Flail.BAR_AT + Vector3.UP * flail._low_grip).distance_to(_gozu.left_palm()))
	assert_gt(seen, 20)
	assert_lt(off, 0.06, "the bar stays in his fist")
	var bones := _gozu._skeleton
	for finger in ["Index3", "Middle3", "Ring3"]:
		var joint := bones.global_transform * bones.get_bone_global_pose(bones.find_bone("mixamorig_LeftHand" + finger)).origin
		assert_lt(joint.distance_to(_gozu.left_palm()), 0.13, "%s is round it" % finger)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.flail.held, 8.0), "then takes the chain")
	assert_lt(_gozu.flail._out, 0.75, "close to its ring")


func test_the_chain_never_grows_longer_than_what_he_holds() -> void:
	var longest := 0.0
	for key: Array in Flail.CAST:
		longest = maxf(longest, (key[1] as Vector3).length())
	assert_lt(longest, Flail.ROPE + Flail.SPARE + 1.4)


func test_the_third_phase_throws_it_away_and_burns() -> void:
	await _start()
	await _to_phase(3)
	assert_null(_gozu.flail)
	assert_true(_gozu.look.burning)


func test_one_huge_blow_still_goes_through_both_changes() -> void:
	await _start()
	_gozu.stats.current_health = 5.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.phase == 3 and _state(_gozu) != &"Shift", 30.0))
	assert_true(_gozu.look.burning)


func test_cannot_be_hurt_while_he_changes() -> void:
	await _start()
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Shift", 4.0))
	assert_true(_gozu.hurtbox.ignores_hits)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) != &"Shift", 14.0))
	assert_false(_gozu.hurtbox.ignores_hits)


func test_reset_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	if phase == 3:
		_gozu.pillars[0].shatter(Vector3.FORWARD)
		_gozu._burns.append(GozuBoss.Burn.spawn(_gozu, Vector3.ZERO, Vector3(0, 0, 5)))
	_gozu.use_attack(_gozu.attacks[0])
	_gozu.state_machine.change_state(&"Idle")
	_gozu.state_machine.change_state(&"Attack")
	await wait_physics_frames(10)
	_gozu.global_position = Vector3(3, 0, 3)
	_gozu.reset_fight()
	_assert_fresh()
	assert_almost_eq(_gozu.global_position.distance_to(Vector3.ZERO), 0.0, 0.01)
	await wait_seconds(0.5)
	assert_false(_gozu.pillars[0].get_node(^"Shape").disabled, "solid again")
	assert_false(_gozu.look.burning)


func test_reset_in_the_middle_of_a_change(phase: int = use_parameters([1, 2])) -> void:
	await _start()
	await _to_phase(phase)
	_gozu.stats.current_health = 1.0
	_gozu.state_machine.change_state(&"Idle")
	_gozu.state_machine.change_state(&"Shift")
	_skip_rage()
	await wait_seconds(2.2)
	_gozu.reset_fight()
	_assert_fresh()
	await wait_physics_frames(3)
	assert_true(_player.camera.current, "his own view")
	assert_eq(_gozu.anim_player.speed_scale, 1.0)
	await wait_seconds(1.6)
	assert_eq(_gozu.phase, 1, "nothing left of the change comes later")
	assert_null(_gozu.flail)
	assert_false(_gozu.look.burning)
	assert_false(_gozu.cages[1].down)


func test_leaving_during_a_change_resets_him() -> void:
	await _start()
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	(shape.shape as CylinderShape3D).radius = 11.5
	(shape.shape as CylinderShape3D).height = 12.0
	arena.add_child(shape)
	_root.add_child(arena)
	_gozu.arena = arena
	_gozu.leave_grace = 0.3
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Shift", 4.0))
	_player.global_position = Vector3(40, 0.05, 0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Idle", 1.0))
	_assert_fresh()
