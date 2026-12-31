extends "res://dev/test/gozu_yard.gd"


func test_only_the_burning_charge_breaks_a_pillar(phase: int = use_parameters([1, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_gozu.state_machine.change_state(&"Idle")
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_gozu.stats.set_current(260.0 if phase == 1 else 100.0, 100.0)
	_gozu.global_position = Vector3(0, 0, -1.5)
	_gozu.rotation.y = 0.0
	_player.global_position = Vector3(0, 0.05, -8.6)
	_gozu._charge_wait = 0.0
	await wait_physics_frames(3)
	assert_eq(_gozu.wants_charge(7.1 if phase == 1 else 6.4), phase == 3, "sees the way free")
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	_gozu.state_machine.change_state(&"Charge")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) != &"Charge", 4.0))
	assert_eq(_gozu.pillars[0].broken, phase == 3)
	assert_eq(_state(_gozu) == &"Stunned", phase == 3, "stunned by it")
	assert_eq(_gozu._burns.size(), 1 if phase == 3 else 0)


func test_a_near_miss_leaves_the_pillar_alone_and_a_touch_breaks_it(aside: float = use_parameters([1.75, -1.75, 0.95, 0.3])) -> void:
	await _start()
	_gozu.enter_phase(3)
	_gozu.state_machine.change_state(&"Idle")
	_gozu.stats.set_current(100.0, 100.0)
	_gozu.global_position = Vector3(aside, 0, -2.5)
	_gozu.rotation.y = 0.0
	_player.global_position = Vector3(aside, 0.05, -11.0)
	_gozu.state_machine.change_state(&"Charge")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) != &"Charge", 4.0))
	assert_eq(_gozu.pillars[0].broken, absf(aside) < 1.05)
	assert_eq(_state(_gozu) == &"Stunned", absf(aside) < 1.05, "stunned whenever one breaks")
	if absf(aside) < 1.05:
		assert_eq(_gozu.anim_player.current_animation, &"crash", "thrown back first")
		await wait_seconds(1.8)
		assert_eq(_state(_gozu), &"Stunned", "long enough to see")


func test_his_club_passes_a_pillar_upright() -> void:
	await _start()
	_gozu.enter_phase(3)
	_gozu.state_machine.change_state(&"Idle")
	_gozu.stats.set_current(100.0, 100.0)
	_gozu.global_position = Vector3(-1.6, 0, -2.5)
	_gozu.rotation.y = 0.0
	_player.global_position = Vector3(-1.6, 0.05, -11.0)
	_gozu.state_machine.change_state(&"Charge")
	var nearest := INF
	while _state(_gozu) == &"Charge":
		await get_tree().process_frame
		for part: float in [0.35, 0.7, 1.0]:
			nearest = minf(nearest, GozuBoss.horizontal_distance_between(_gozu._weapon.global_position - _gozu._weapon.global_basis.z * part, _gozu.pillars[0].global_position))
	assert_false(_gozu.pillars[0].broken)
	assert_gt(nearest, 0.55, "never through it")


func test_the_smashed_cage_hurts_only_where_it_was_marked(under: bool = use_parameters([true, false])) -> void:
	await _start()
	await _to_phase(2)
	_look_away()
	_gozu.stats.current_health = _gozu.phase_three_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	_player.global_position = _gozu.global_position + _gozu.global_position.direction_to(_player.global_position) * 2.5
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Shift" and not _gozu._drops.is_empty() and _gozu.state_machine.current_state._elapsed > 1.4 and not _gozu.state_machine.current_state._raging, 9.0), "warns")
	var spot: Vector3 = _gozu._drops[-1].global_position
	_player.stats.set_current(100.0, 100.0)
	_player.global_position = spot if under else spot + Vector3(2.0, 0.05, 0.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.flail == null, 3.0), "smashed")
	assert_eq(_player.stats.current_health < 100.0, under)


func test_without_a_scene_the_hero_is_shoved_from_the_cage_he_takes_down() -> void:
	await _start()
	_look_away()
	_player.global_position = Vector3(2.0, 0.05, -1.6)
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Shift")
	_skip_rage()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_instance_valid(_gozu.flail), 8.0))
	await wait_seconds(0.6)
	assert_gt(GozuBoss.horizontal_distance_between(_player.global_position, _gozu.flail.at), 1.05)
	assert_gt(_gozu.horizontal_distance_to(_player.global_position), 2.8, "clear of his club too")


func test_no_camera_way_through_cages_pillars_or_him() -> void:
	await _start()
	var sight: GozuBoss.Sight = _gozu.sight
	for thing: Vector3 in [_gozu.cages[1].center(), _gozu.pillars[0].global_position + Vector3.UP * 1.5, _gozu.global_position + Vector3.UP * 1.5]:
		assert_false(sight.way_is_free(thing + Vector3(3, 0, 0.4), thing + Vector3(-3, 0, 0.4)))
		assert_true(sight.way_is_free(thing + Vector3(3, 0, 2.2), thing + Vector3(-3, 0, 2.2)))


func test_he_steps_clear_of_the_cage_before_his_face_is_shown() -> void:
	await _start()
	var beside: Vector3 = _gozu.cages[1].global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, 1.3)
	assert_gt(GozuBoss.horizontal_distance_between(beside + _gozu.sight.step_clear(beside), _gozu.cages[1].global_position), 2.0)
	assert_eq(_gozu.sight.step_clear(Vector3(-6, 0.05, -6)), Vector3.ZERO, "stays where nothing hangs")


func test_a_dropped_coil_lies_flat() -> void:
	await _start()
	var hand := Vector3(3, 1.5, 0)
	var coil: Node3D = Flail.Fallen.drop(_gozu, hand, hand + Vector3.DOWN * 1.04, 1.0, 3.96)
	coil.let_go()
	await wait_seconds(0.8)
	for point: Vector3 in coil._rope.points:
		assert_lt(point.y, 0.35)


func test_a_broken_cage_ends_up_on_its_side() -> void:
	await _start()
	var cage: Node3D = _gozu.cages[1]
	cage.fall(0.0)
	var bits: Node3D = null
	await wait_seconds(2.0)
	for node in _root.get_children():
		if node.get_script() == GozuBoss.Cage.Bits:
			bits = node
	assert_not_null(bits)
	var body: MeshInstance3D = bits._pieces[0]["node"]
	assert_lt(absf(body.global_basis.y.normalized().y), 0.15, "lies")
	assert_almost_eq(body.global_position.y, 0.53, 0.12, "on the ground")
	await wait_seconds(2.0)
	assert_gt(bits._pieces.size(), 30, "fell apart into its bars")
	for piece: Dictionary in bits._pieces:
		assert_almost_eq(piece["node"].global_position.y - bits._half_height(piece["node"]), 0.0, 0.05, "lies on the ground")
	var rounds := bits.find_children("*", "StaticBody3D", true, false)
	assert_eq(rounds.size(), 3, "floor, ring and roof are solid")
	for wood: StaticBody3D in rounds:
		assert_eq(wood.collision_layer & (_gozu.collision_mask | _player.spring_arm.collision_mask), 0, "never in his way or the camera's")
		_player.global_position = wood.global_position + Vector3.UP * 0.6
		_player.velocity = Vector3.ZERO
		await wait_seconds(0.5)
		assert_gt(_player.global_position.y, 0.05, "holds the hero up")


func test_burning_ground_stings_and_never_blocks() -> void:
	await _start()
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var burn: Node3D = GozuBoss.Burn.spawn(_gozu, Vector3(-3, 0, 5), Vector3(3, 0, 5))
	assert_eq(burn.find_children("*", "CollisionObject3D", true, false).size(), 0)
	_player.stats.set_current(100.0, 100.0)
	await wait_seconds(0.6)
	assert_eq(_player.stats.current_health, 100.0 - burn.damage)
	_player.global_position = Vector3(0, 0.05, 7)
	await wait_seconds(1.0)
	assert_eq(_player.stats.current_health, 100.0 - burn.damage)


func test_walks_round_a_pillar() -> void:
	await _start()
	_gozu.global_position = Vector3(0, 0, -4.6)
	_player.global_position = Vector3(0, 0.05, -13)
	_gozu.charge_attack = null
	_gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.global_position.z < -8.5, 5.0), "past it")


func test_killing_him_in_every_phase_ends_it(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_gozu.stats.take_damage(999.0)
	assert_eq(_state(_gozu), &"Dead")
	assert_null(_gozu.flail)
	assert_eq(_gozu._burns.size() + _gozu._drops.size(), 0)
	var gozu: WeakRef = weakref(_gozu)
	_gozu = null
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		get_tree().paused = false
		return gozu.get_ref() == null, 7.0), "gone")


func test_nothing_new_is_saved() -> void:
	await _start()
	assert_false(_gozu.has_method(&"save_state"))


func test_the_fire_runs_behind_him_and_burns_only_where_it_is_lit() -> void:
	await _start()
	_player.global_position = Vector3(40, 0.05, 40)
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var burn: Node3D = GozuBoss.Burn.trail(_gozu, Vector3.ZERO, Vector3.FORWARD)
	burn.follow(Vector3(0, 0, -3))
	await wait_seconds(0.3)
	assert_true(burn.holds(Vector3(0, 0, -1)), "lit where he was")
	assert_false(burn.holds(Vector3(0, 0, -3)), "not under him")
	assert_false(burn.holds(Vector3(0, 0, -8)), "not ahead of him")
	await wait_seconds(1.4)
	burn.follow(Vector3(0, 0, -9))
	burn.stop_growing()
	await wait_seconds(1.0)
	assert_false(burn.holds(Vector3(0, 0, -1)), "goes out first where it was lit first")
	assert_true(burn.holds(Vector3(0, 0, -7)))
	var left: WeakRef = weakref(burn)
	burn = null
	assert_true(await wait_until(func() -> bool: return left.get_ref() == null, 4.0), "gone")


func test_the_dragged_cage_stays_on_the_ground_and_beside_him() -> void:
	await _start()
	await _to_phase(2)
	_gozu.charge_attack = null
	_gozu.attacks = []
	_gozu.second_cut_off = null
	_gozu.cut_off_attack = null
	_gozu.state_machine.change_state(&"Chase")
	var nearest := INF
	var deepest := INF
	var fastest := 0.0
	var spent := 0.0
	var last: Vector3 = _gozu.flail.at
	for i in 240:
		_player.global_position = _gozu.global_position + Vector3.FORWARD.rotated(Vector3.UP, i * 0.03) * 6.0
		await get_tree().process_frame
		var flail: Node3D = _gozu.flail
		var off: Vector3 = (flail.at - _gozu.global_position) * Vector3(1, 0, 1)
		if i > 30:
			nearest = minf(nearest, off.length())
		deepest = minf(deepest, flail.at.y - flail._low_edge())
		spent += get_process_delta_time()
		if i % 10 == 0:
			if i > 30:
				fastest = maxf(fastest, last.distance_to(flail.at) / spent)
			last = flail.at
			spent = 0.0
	assert_gt(deepest, -0.01, "never in the ground")
	assert_gt(nearest, 0.95, "never in his body")
	assert_lt(fastest, 16.0, "never jumps")


func test_makes_his_rounds_outside_a_fight() -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(60, 0.05, 0)
	_root.add_child(_player)
	_gozu = GOZU.instantiate()
	for spot: Vector3 in [Vector3(0, 2.95, -1.3), Vector3(5, 2.95, 0)]:
		var cage: Node3D = CAGE.instantiate()
		cage.position = spot
		_root.add_child(cage)
		_gozu.cages.append(cage)
	_gozu.lock_cage = _gozu.cages[0]
	_gozu.arena = Area3D.new()
	_root.add_child(_gozu.arena)
	_root.add_child(_gozu)
	await wait_physics_frames(10)
	assert_eq(_gozu.anim_player.current_animation, &"check")
	for cage in _gozu.cages:
		assert_not_null(_gozu.look.spirit_in(cage), "one in each cage")
	_gozu.play_anim(&"run")
	assert_eq(_gozu.anim_player.current_animation, &"check")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.rounds.stop == 1 and _gozu.rounds.doing == 2, 20.0), "at the next cage")
	assert_almost_eq(_gozu.horizontal_distance_to(_gozu.cages[1].global_position), 1.31, 0.2)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.anim_player.current_animation == &"count", 10.0), "counts them")
	var place: Vector3 = _gozu.global_position
	_gozu.arena = null
	_player.global_position = Vector3(0, 0.05, 6)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Chase", 3.0))
	assert_lt(_gozu.global_position.distance_to(place), 1.0, "fights from where he is")
	await wait_physics_frames(5)
	assert_ne(_gozu.anim_player.current_animation, &"count")
	assert_not_null(_gozu.look.spirit_in(_gozu.cages[0]), "they stay locked in")
	_player.global_position = Vector3(60, 0.05, 0)
	_gozu.arena = Area3D.new()
	_root.add_child(_gozu.arena)
	_gozu.reset_fight()
	await wait_physics_frames(5)
	assert_eq(_gozu.anim_player.current_animation, &"check", "back to it after a fight")
	assert_eq(_gozu.rounds.stop, 0)


func test_the_spirits_go_free_with_their_cages() -> void:
	await _start()
	_gozu.look.call_spirits()
	await _to_phase(2)
	await wait_seconds(0.5)
	for cage in _gozu.cages:
		assert_null(_gozu.look.spirit_in(cage))


func test_the_spirits_hide_and_stay_hidden_until_he_is_back() -> void:
	await _start()
	_gozu.look.call_spirits()
	var onibi: Node3D = (load("res://assets/cave/onibi.tscn") as PackedScene).instantiate()
	_root.add_child(onibi)
	_gozu.blue_flames.append(onibi)
	_gozu._meet()
	await wait_seconds(0.8)
	assert_false(onibi.get_node(^"Light").visible)
	for cage in _gozu.cages:
		assert_lt(_gozu.look.spirit_in(cage).scale.x, 0.1, "small")
	await wait_seconds(0.5)
	assert_lt(_gozu.look.spirit_in(_gozu.cages[0]).scale.x, 0.1, "stays so")
	_gozu.lock_cage = _gozu.cages[0]
	_gozu.rounds = GozuBoss.Rounds.new(_gozu)
	_gozu.arena = Area3D.new()
	_root.add_child(_gozu.arena)
	_gozu.reset_fight()
	await wait_seconds(0.8)
	assert_true(onibi.get_node(^"Light").visible)
	assert_gt(_gozu.look.spirit_in(_gozu.cages[0]).scale.x, 0.25, "back with him at his rounds")


func test_the_torches_burn_all_the_time() -> void:
	var map: Node = (load("res://levels/map/map.tscn") as PackedScene).instantiate()
	for flame: Node in map.get_node(^"Cave/Gozu").blue_flames:
		assert_eq(flame.get_parent().name, &"Onibi")
	var center: Vector3 = map.get_node(^"Cave/GozuArena/Barrier").position
	for torch: Node3D in map.get_node(^"Cave/GozuRoom/Torches").get_children():
		assert_gt((torch.get_node(^"Light") as OmniLight3D).omni_range, torch.position.distance_to(center), "%s lights his room" % torch.name)
	map.free()


func test_he_stands_still_while_the_scene_waits(doing: int = use_parameters([0, 2])) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(60, 0.05, 0)
	_root.add_child(_player)
	_gozu = GOZU.instantiate()
	for spot: Vector3 in [Vector3(0, 2.95, -1.3), Vector3(5, 2.95, 0)]:
		var cage: Node3D = CAGE.instantiate()
		cage.position = spot
		_root.add_child(cage)
		_gozu.cages.append(cage)
	_gozu.lock_cage = _gozu.cages[0]
	_gozu.arena = Area3D.new()
	_root.add_child(_gozu.arena)
	_root.add_child(_gozu)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.rounds.doing == doing and (doing == 2 or _gozu.velocity.length() > 1.0), 12.0))
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_seconds(0.5)
	assert_eq(_gozu.anim_player.current_animation, &"idle" if doing == 0 else &"check", "no steps on the spot, but he ends what his hands do")


func test_the_blue_edge_is_there_only_while_the_ring_burns() -> void:
	await _start()
	var barrier := StubBarrier.new()
	_root.add_child(barrier)
	_gozu.barrier = barrier
	await wait_seconds(1.0)
	assert_eq(_gozu.look.fire_edge, 0.0, "dark before the fight")
	barrier._up = true
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.look.fire_edge == 1.0, 3.0))
	barrier._up = false
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.look.fire_edge == 0.0, 3.0))


func test_the_late_torches_burn_only_once_he_is_gone() -> void:
	await _start()
	for beaten in [true, false]:
		var room := Node3D.new()
		_root.add_child(room)
		var boss: ArenaBoss = (load("res://characters/enemies/gozu/gozu.tscn") as PackedScene).instantiate()
		room.add_child(boss)
		var torches: Node3D = (load("res://levels/map/late_torches.gd") as GDScript).new()
		torches.boss = boss
		var torch: Node3D = (load("res://assets/cave/torch_wall.tscn") as PackedScene).instantiate()
		torches.add_child(torch)
		room.add_child(torches)
		assert_false(torch.get_node(^"Light").visible, "dark while he lives")
		assert_false(torch.get_node(^"Fire").visible)
		if beaten:
			boss.stats.set_current(0.0, 9999)
			boss.queue_free()
		else:
			boss.remove_beaten()
		await wait_seconds(1.5)
		assert_true(torch.get_node(^"Light").visible, "lit after the fight and after a load")
		assert_true(torch.get_node(^"Fire").visible)
		assert_eq((torch.get_node(^"Light") as OmniLight3D).omni_range, 6.0)
		room.queue_free()


func test_the_map_has_his_late_torches() -> void:
	var map: Node = (load("res://levels/map/map.tscn") as PackedScene).instantiate()
	var torches: Node = map.get_node(^"Cave/GozuRoom/LateTorches")
	assert_eq(torches.boss, map.get_node(^"Cave/Gozu"))
	assert_eq(torches.get_child_count(), 2)
	map.free()
