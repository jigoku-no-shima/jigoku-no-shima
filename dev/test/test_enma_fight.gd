extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const DESK := preload("res://assets/summit/enma_desk.tscn")
const SEAT := preload("res://assets/summit/enma_seat.tscn")
const Wedge := preload("res://characters/enemies/enma/fire/enma_wedge_fire.gd")
const FIGHT := {"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}}

var _player: Player
var _enma: EnmaBoss


func before_each() -> void:
	super.before_each()
	Inventory.load_state({})
	Missions.load_state({"active": []})


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Missions.set_process(true)
	Missions.load_state({"active": []})


func _start(awake := true) -> void:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 12.6
	cylinder.height = 12.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 6)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	_enma = ENMA.instantiate()
	_enma.arena = arena
	_enma.position = Vector3(0, 0, -6.5)
	_enma.rotation.y = PI
	_enma.desk = DESK.instantiate()
	_enma.seat = SEAT.instantiate()
	for wood: Node3D in [_enma.desk, _enma.seat]:
		wood.position = _enma.position
		_root.add_child(wood)
	_root.add_child(_enma)
	if awake:
		Missions.load_state(FIGHT)
	await wait_physics_frames(5)


func _to_phase(phase: int) -> void:
	for health: float in [_enma.phase_two_health, _enma.phase_three_health].slice(0, phase - 1):
		_enma.stats.current_health = health - 1.0
		_enma.state_machine.change_state(&"Idle")
		_enma.state_machine.change_state(&"Chase")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) == &"Shift", 4.0), "changes")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) != &"Shift", 6.0), "changed")
	assert_eq(_enma.phase, phase)


func _still() -> void:
	_enma.state_machine.change_state(&"Idle")
	_enma.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _assert_fresh() -> void:
	assert_eq(_state(_enma), &"Idle")
	assert_eq(_enma.phase, 1)
	assert_true(_enma.is_seated())
	assert_eq(_enma.stats.current_health, _enma.stats.get_stat(StatNames.MAX_HEALTH))
	assert_almost_eq(_enma.global_position.distance_to(Vector3(0, 0, -6.5)), 0.0, 0.05)
	assert_false(is_instance_valid(_enma.burning) and _enma.burning.edge_burns)
	assert_true(_enma.moves._strikes.is_empty())
	assert_false(_enma.hurtbox.ignores_hits)
	for wood in [_enma.desk, _enma.seat]:
		assert_false(wood.broken, "stands again")
		assert_true(wood.get_node(^"Model").visible)


func test_every_move_has_its_clip() -> void:
	await _start()
	for id: StringName in _enma.Moves.CLIPS:
		var clip: StringName = _enma.Moves.CLIPS[id]
		assert_true(_enma.has_anim(clip), clip)
		assert_gt(_enma.anim_player.get_animation(clip).length + 0.65, _enma.Moves.LENGTHS[id], id)
	for clip in [&"write", &"entrance", &"sit", &"stand_up", &"ignite"]:
		assert_true(_enma.has_anim(clip), clip)
	for attack in _enma.attacks + _enma.third_attacks:
		assert_gt(attack.hit_start / (attack.speed * _enma.enrage_speed), 0.8, "%s warns" % attack.anim)


func test_writes_until_he_is_spoken_to_and_can_be_reached_over_the_desk() -> void:
	await _start(false)
	assert_eq(_enma.anim_player.current_animation, &"write")
	assert_false(_enma.hurtbox.monitorable)
	_player.global_position = Vector3(0, 0.05, -3.9)
	await wait_physics_frames(5)
	var area: Area3D = _player.get_node(^"InteractionArea")
	assert_true(area.overlaps_body(_enma), "talk to him from the front of the desk")
	_enma.play_anim(&"run")
	assert_eq(_enma.anim_player.current_animation, &"write")


func test_stays_on_his_seat_and_is_hurt_there(spot: Vector3 = use_parameters([Vector3(0, 0.05, -3.0), Vector3(3.6, 0.05, -6.5), Vector3(-3.6, 0.05, -6.5), Vector3(0, 0.05, -9.4)])) -> void:
	await _start()
	_still()
	Inventory.add(&"sword", 1)
	_player.equip(&"sword")
	_player.global_position = spot
	var before := _enma.stats.current_health
	var toward := (_enma.global_position - spot) * Vector3(1, 0, 1)
	await wait_physics_frames(10)
	for i in 80:
		_player.move_and_collide(toward.normalized() * 0.05)
	await wait_physics_frames(5)
	_player.armature.rotation.y = _player.yaw_toward(_enma.global_position)
	_player.state_machine.change_state(&"Attack")
	await wait_seconds(0.7)
	assert_lt(_enma.stats.current_health, before, "the sword reaches him")
	assert_almost_eq(_enma.global_position.y, 0.0, 0.05, "not lifted by his seat")


func test_the_lock_holds_over_the_desk() -> void:
	await _start()
	_still()
	_player.global_position = Vector3(0.6, 0.05, -3.9)
	await wait_physics_frames(3)
	_player.lock_on._set_target(_enma)
	await wait_seconds(2.0)
	assert_true(_player.lock_on.is_locked())


func test_no_seated_move_turns_or_moves_him(id: StringName = use_parameters([&"taps", &"scroll", &"pound"])) -> void:
	await _start()
	_enma.state_machine.change_state(&"Idle")
	_enma.move = id
	_enma.state_machine.change_state(&"Move")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) != &"Move", 4.0))
	assert_almost_eq(_enma.global_position.distance_to(Vector3(0, 0, -6.5)), 0.0, 0.02)
	assert_almost_eq(absf(wrapf(_enma.rotation.y, -PI, PI)), PI, 0.01)


func test_marks_hit_only_where_they_lie() -> void:
	await _start()
	_still()
	_enma.move = &"spear"
	_player.stats.set_current(100.0, 100.0)
	_enma.moves.begin()
	_enma.moves._aim_spear(0.1)
	_player.global_position = Vector3(3.0, 0.05, 0)
	await wait_physics_frames(3)
	_enma.moves.update(0.2)
	assert_eq(_player.stats.current_health, 100.0, "beside it")
	_enma.moves._elapsed = 0.0
	_enma.moves._aim_spear(0.1)
	_player.global_position = Vector3(0, 0.05, 0)
	await wait_physics_frames(3)
	_enma.moves.update(0.2)
	assert_eq(_player.stats.current_health, 100.0 - _enma.spear_damage, "in its way")
	_enma.moves.stop()


func test_the_spear_strikes_the_middle_of_its_mark() -> void:
	await _start()
	await _to_phase(3)
	_player.stats.set_current(9999.0, 100.0)
	_borrow(&"spear")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.moves._elapsed >= _enma.moves.SPEARS[0].y + 0.04, 3.0))
	var place := _enma.moves._strikes[0].place
	var tip := place.affine_inverse() * _enma.look.spear_tip(0.0)
	var spot := place.affine_inverse() * _player.global_position
	gut.p("SPEAR tip %s, player %s in the mark" % [tip, spot])
	assert_lt(absf(tip.x), 0.35, "the point comes down on the middle line")
	assert_lt(absf(spot.x), 0.6, "and the mark lies on the player")


func test_jumping_clears_the_pound() -> void:
	await _start()
	_still()
	_player.global_position = Vector3(0, 0.05, -3.5)
	_player.stats.set_current(100.0, 100.0)
	await wait_physics_frames(3)
	_enma.move = &"pound"
	_enma.moves.begin()
	_player.state_machine.change_state(&"Jump")
	await wait_physics_frames(8)
	_enma.moves.update(1.06)
	assert_eq(_player.stats.current_health, 100.0)
	_enma.moves.stop()


func test_the_second_phase_stands_up_and_clears_the_court() -> void:
	await _start()
	await _to_phase(2)
	assert_false(_enma.is_seated())
	for wood in [_enma.desk, _enma.seat]:
		assert_true(wood.broken)
		assert_eq(wood.find_children("*", "CollisionShape3D", true, false).size(), 0)
	assert_true(_enma._desk_shape.disabled, "nothing left to run into")
	assert_true(_enma._seat_back.disabled, "nothing left to run into")


func test_the_third_phase_burns_and_always_leaves_room() -> void:
	await _start()
	await _to_phase(3)
	var burning: Node3D = _enma.burning
	assert_true(burning.edge_burns)
	assert_true(burning.holds(burning.global_position + Vector3(0, 0, 11.5)))
	burning.hot = true
	for index in 4:
		burning.pair = index
		var free := 0
		for i in 16:
			if not burning.holds(burning.global_position + Vector3(0, 0, 7).rotated(Vector3.UP, TAU * (i + 0.5) / 16.0)):
				free += 1
		assert_eq(free, 12, "three quarters stay free")
		assert_false(burning.holds(burning.global_position), "and the middle")
	assert_eq(burning.find_children("*", "CollisionObject3D", true, false).size(), 0, "fire never blocks")


func test_fire_never_starts_where_he_rests() -> void:
	await _start()
	await _to_phase(3)
	_still()
	_enma.global_position = Vector3(0, 0, 6)
	for i in 30:
		assert_false(_enma.burning._in_pair(_enma.global_position, _enma.burning._choose(), 0.0))


func test_cannot_be_hurt_while_he_changes() -> void:
	await _start()
	_enma.stats.current_health = _enma.phase_two_health - 1.0
	_enma.state_machine.change_state(&"Idle")
	_enma.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) == &"Shift", 4.0))
	assert_true(_enma.hurtbox.ignores_hits)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) != &"Shift", 6.0))
	assert_false(_enma.hurtbox.ignores_hits)


func test_one_huge_blow_still_goes_through_both_changes() -> void:
	await _start()
	_enma.stats.current_health = 5.0
	_enma.state_machine.change_state(&"Idle")
	_enma.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.phase == 3 and _state(_enma) != &"Shift", 12.0))


func test_reset_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_enma.state_machine.change_state(&"Idle")
	_enma.move = [&"taps", &"verdict", &"cage"][phase - 1]
	_enma.state_machine.change_state(&"Move")
	await wait_seconds(0.7)
	_player.respawn()
	_assert_fresh()
	await wait_seconds(1.2)
	assert_false(is_instance_valid(_enma.burning), "the fire is out")
	assert_false(_enma._desk_shape.disabled, "solid again")
	assert_false(_enma._seat_back.disabled, "solid again")
	assert_eq(_enma.anim_player.current_animation, &"write", "writes again")
	assert_true(_enma.look._brush.visible)
	assert_false(_enma.look._stamp.visible)
	assert_false(_enma.look._cage.visible)


func test_dying_to_him_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_enma.state_machine.change_state(&"Idle")
	_enma.move = [&"scroll", &"verdict", &"spear"][phase - 1]
	_enma.state_machine.change_state(&"Move")
	await wait_seconds(1.25)
	_player.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), _player.is_alive, 6.0), "respawned")
	await wait_seconds(0.5)
	_assert_fresh()
	assert_true(_enma.look._brush.visible, "writes again")
	assert_false(_enma.look._stamp.visible)
	assert_false(_enma.look._spear.visible)
	_player.global_position = Vector3(0, 0.05, -1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) == &"Move", 12.0), "fights again")


func test_reset_in_the_middle_of_a_change(phase: int = use_parameters([1, 2])) -> void:
	await _start()
	await _to_phase(phase)
	_enma.stats.current_health = 100.0
	_enma.state_machine.change_state(&"Idle")
	_enma.state_machine.change_state(&"Shift")
	await wait_seconds(1.0)
	_enma.reset_fight()
	_assert_fresh()
	await wait_seconds(2.0)
	assert_eq(_enma.phase, 1, "nothing left of the change comes later")
	assert_false(_enma.desk.broken)
	assert_false(_enma.seat.broken)
	assert_false(is_instance_valid(_enma.burning))


func test_leaving_resets_him() -> void:
	await _start()
	_enma.leave_grace = 0.3
	await _to_phase(3)
	_player.global_position = Vector3(40, 0.05, 0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.phase == 1, 6.0))
	_assert_fresh()


func test_killing_him_in_every_phase_ends_it(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_enma.stats.take_damage(9999.0)
	assert_eq(_state(_enma), &"Dead")
	assert_true(_enma.desk.broken)
	assert_true(_enma.seat.broken)
	assert_true(_enma.moves._strikes.is_empty())
	assert_true(Missions.is_done(&"jigoku_no_shima"))
	await wait_seconds(1.5)
	assert_false(is_instance_valid(_enma.burning), "the fire goes out with him")


func test_the_lights_on_his_desk_burn_at_night_and_go_out_with_it() -> void:
	await _start(false)
	var lights: Node3D = _enma.desk.get_node(^"Lights")
	await wait_process_frames(3)
	assert_false(lights.visible, "nothing by day")
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_energy_multiplier = 0.34
	_root.add_child(air)
	await wait_process_frames(3)
	assert_true(lights.visible)
	assert_gt((lights.get_node(^"Lamp/Light") as OmniLight3D).light_energy, 1.0)
	_enma.break_desk()
	await wait_process_frames(3)
	assert_false(lights.visible)
	_enma.reset_fight()
	await wait_process_frames(3)
	assert_true(lights.visible)


func _borrow(id: StringName) -> void:
	_enma.global_position = Vector3(0, 0, -3)
	_enma.state_machine.change_state(&"Idle")
	_enma.move = id
	_enma.state_machine.change_state(&"Move")


func _assert_holds_the_stamp() -> void:
	assert_true(_enma.look._stamp.visible)
	assert_eq(_enma.look._stamp_drop, 0.0, "in his hand")
	assert_false(_enma.look._spear.visible)
	assert_false(_enma.look._cage.visible)
	assert_false(_enma.look._chain.visible)


func test_a_weapon_comes_up_and_the_stamp_comes_back(id: StringName = use_parameters([&"spear", &"cage"])) -> void:
	await _start()
	await _to_phase(3)
	_player.stats.set_current(9999.0, 100.0)
	_borrow(id)
	var weapon: Node3D = _enma.look._spear if id == &"spear" else _enma.look._cage
	await wait_seconds(0.3)
	assert_false(weapon.visible, "nothing in his hand before the stamp is gone")
	await wait_seconds(1.1)
	assert_true(weapon.visible)
	assert_false(_enma.look._stamp.visible, "one weapon at a time")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) != &"Move", 5.0))
	_assert_holds_the_stamp()


func test_a_broken_off_weapon_gives_the_stamp_back(case: Array = use_parameters([[&"spear", 0.4], [&"spear", 1.2], [&"spear", 3.1], [&"cage", 0.7], [&"cage", 2.0], [&"cage", 3.3]])) -> void:
	await _start()
	await _to_phase(3)
	_player.stats.set_current(9999.0, 100.0)
	_borrow(case[0])
	await wait_seconds(case[1])
	_enma.state_machine.change_state(&"Idle")
	_still()
	await wait_seconds(0.7)
	_assert_holds_the_stamp()


func test_the_cage_hits_only_where_it_flies() -> void:
	await _start()
	_still()
	_enma.look._cage.global_position = _enma.global_position + Vector3(4.5, 2, 0)
	assert_true(_enma.look.cage_meets(_enma.global_position + Vector3(4, 0, 0.8)))
	assert_false(_enma.look.cage_meets(_enma.global_position + Vector3(-4, 0, 0)))
	assert_false(_enma.look.cage_meets(_enma.global_position + Vector3(0, 0, 4)))


func test_the_arms_of_his_seat_burst_first_and_come_back() -> void:
	await _start()
	_enma.stats.current_health = _enma.phase_two_health - 1.0
	_enma.state_machine.change_state(&"Idle")
	_enma.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) == &"Shift", 4.0))
	await wait_seconds(1.05)
	var arms: Array[Node3D] = []
	for side: String in ["seat_arm_l", "seat_arm_r"]:
		arms.append(_enma.seat.get_node(^"Model").find_child(side, true, false))
		assert_false(arms[-1].visible, side)
	assert_false(_enma.seat.broken, "the back still stands")
	_enma.reset_fight()
	for arm in arms:
		assert_true(arm.visible)


func test_nothing_new_is_saved() -> void:
	await _start()
	assert_false(_enma.has_method(&"save_state"))
	assert_false(_enma.desk.has_method(&"save_state"))


func test_the_map_gives_him_his_court() -> void:
	var state := (load("res://levels/map/map.tscn") as PackedScene).get_state()
	for i in state.get_node_count():
		if String(state.get_node_path(i)) != "./Summit/Enma":
			continue
		var given := {}
		for k in state.get_node_property_count(i):
			given[state.get_node_property_name(i, k)] = state.get_node_property_value(i, k)
		assert_eq(given[&"desk"], ^"../EnmaCourt/Desk")
		assert_eq(given[&"seat"], ^"../EnmaCourt/Seat")
		assert_eq(given[&"removed_on_defeat"], [^"../EnmaCourt"])


func test_his_whole_body_is_open_after_the_flop() -> void:
	await _start()
	await _to_phase(2)
	_still()
	_enma.play_anim(&"belly_flop", 0.0)
	_enma.anim_player.seek(2.2, true)
	await wait_physics_frames(3)
	var box := _enma.hurtbox_shape.shape as BoxShape3D
	assert_not_null(box, "lies")
	assert_lt(-_enma.hurtbox_shape.position.z - box.size.z / 2.0, -1.0, "from his feet")
	assert_gt(-_enma.hurtbox_shape.position.z + box.size.z / 2.0, 4.5, "to his head")
	_enma.play_anim(&"stun", 0.0)
	await wait_physics_frames(3)
	assert_eq(_enma.hurtbox_shape.shape, _enma._hurt_shape, "stands again")
	assert_eq(_enma.hurtbox_shape.position, _enma._hurt_rest)


func test_the_cage_reaches_all_round_him() -> void:
	await _start()
	_borrow(&"cage")
	await wait_physics_frames(2)
	var strike: EnmaStrike = _enma.moves._strikes[0]
	for away: float in [0.5, 1.8, 6.0]:
		for turn in 4:
			assert_true(strike.holds(_enma.global_position + Vector3.FORWARD.rotated(Vector3.UP, PI / 2.0 * turn) * away))
	assert_true(_enma.ghosts._ghosts[&"cage"].visible, "Gozu stands behind him")


func test_the_spear_goes_into_the_ground_as_it_bursts() -> void:
	await _start()
	_borrow(&"spear")
	for times in _enma.Moves.SPEARS:
		while _enma.moves._elapsed < times.y:
			await get_tree().process_frame
		await get_tree().process_frame
		assert_almost_eq(_enma.look._spear_point().y, _enma.global_position.y - 0.1, 0.12, "the point is in the ground")


func test_the_fire_on_the_floor_goes_out_with_the_court_and_gives_its_place_back() -> void:
	await _start()
	await _to_phase(3)
	_still()
	var others: int = Wedge.LiveFire.others
	_enma.burning.pair = 1
	_enma.burning._burn_wedges()
	await wait_process_frames(3)
	var fires: Array[Node] = _enma.burning.get_children().filter(func(child: Node) -> bool: return child is Wedge or child is EnmaBoss.Flames)
	assert_eq(fires.size(), 2, "one for each side")
	_enma.reset_fight()
	await wait_seconds(1.4)
	for fire: Variant in fires:
		assert_false(is_instance_valid(fire))
	assert_eq(Wedge.LiveFire.others, others)


func test_the_broken_desk_and_seat_never_lie_in_the_hero() -> void:
	await _start()
	_still()
	_player.global_position = _enma.position + Vector3(0.4, 0.05, 5.0)
	await wait_physics_frames(3)
	_enma.break_desk()
	_enma._break_seat()
	var pieces: Array = _enma.desk._shards[0]._pieces + _enma.seat._shards[0]._pieces
	assert_gt(pieces.size(), 20)
	var way := _player.global_position
	var walked := 0.0
	for i in 150:
		_player.global_position.x = _enma.position.x + sin(i * 0.05) * 2.0
		await get_tree().process_frame
		await get_tree().process_frame
		walked += _player.global_position.distance_to(way)
		way = _player.global_position
		for piece: Dictionary in pieces:
			if not is_instance_valid(piece["node"]):
				continue
			var node: MeshInstance3D = piece["node"]
			var box := node.mesh.get_aabb()
			var middle := _player.global_position + Vector3.UP * 0.6
			var near := node.global_transform * (node.global_transform.affine_inverse() * middle).clamp(box.position, box.end)
			if near.distance_to(middle) < 0.12:
				fail_test("a shard is inside him")
				return
	assert_gt(walked, 3.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.desk._shards.is_empty() and _enma.seat._shards.is_empty(), 5.0), "and they are gone")
