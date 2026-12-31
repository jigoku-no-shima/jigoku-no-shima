extends "res://dev/test/boss_yard.gd"

const BladePath := preload("res://characters/player/blade_path.gd")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")

var _player: Player
var _giant: AkanameGiant
var _hits: Array[float] = []


func _start(step := 1, active := ["foul_water"]) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 5)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	_hits.clear()
	_player.hurtbox.hit_received.connect(func(damage: float) -> void: _hits.append(damage))
	Missions.load_state({"active": active, "steps": {"foul_water": step}})
	Missions._popups.clear()
	_giant = GIANT.instantiate()
	_root.add_child(_giant)
	await wait_physics_frames(3)


func _calm() -> void:
	_giant._lash_at = INF
	_giant._pounce_at = INF
	_giant._wall_at = INF


func _heal() -> void:
	_player.stats.set_current(100.0, 100.0)


func _wall() -> void:
	var wall := Node3D.new()
	wall.position = Vector3(0, 0, -7)
	_root.add_child(wall)
	_giant.walls.assign([wall])


func _to_phase(phase: int) -> void:
	_calm()
	for health: float in [_giant.phase_two_health, _giant.phase_three_health].slice(0, phase - 1):
		var state := &"Flood" if _giant.phase == 1 else &"Break"
		_giant.stats.current_health = health - 1.0
		_giant.state_machine.change_state(&"Chase")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_giant) == state, 4.0), "turns")
		_heal()
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_giant) != state, 6.0), "turned")
		_calm()
	_heal()
	assert_eq(_giant.phase, phase)


func _assert_fresh() -> void:
	assert_eq(_giant.phase, 1)
	assert_false(_giant.broken)
	assert_eq(_giant.stats.current_health, _giant.stats.get_stat(StatNames.MAX_HEALTH))
	assert_true(_giant.slime.is_dry(), "clean floor")
	assert_eq(_giant.globs.size(), 0)
	assert_true((_giant._pieces[0] as Node3D).visible, "tub whole")
	assert_almost_eq((_giant.body_shape.shape as CapsuleShape3D).height, AkanameGiant.TUB_HEIGHT, 0.001)
	assert_almost_eq(_giant.body_shape.position.z, 0.0, 0.001)
	assert_eq(_giant.pose.grip + _giant.pose.gulp + _giant.pose.jerk, 0.0, "nothing left of a pose")


func test_he_licks_outside_a_fight() -> void:
	await _start()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var tub: Node3D = _giant.get_node(^"WashTub")
	_giant.state_machine.change_state(&"Idle")
	_giant._risen = false
	await wait_process_frames(4)
	assert_true(tub.visible)
	assert_true(_giant.tongue.is_held())
	assert_eq(tub.find_children("*", "CollisionObject3D", true, false).size(), 0, "nothing solid")
	_giant.play_anim(&"run")
	await wait_process_frames(20)
	assert_false(tub.visible)
	assert_false(_giant.tongue.is_held())
	_giant.play_anim(&"idle")
	await wait_process_frames(4)
	assert_false(tub.visible)
	assert_eq(_giant.anim_player.current_animation, &"idle")
	_giant.reset_fight()
	await wait_process_frames(4)
	assert_true(tub.visible, "back to it after a fight")
	assert_true(_giant.tongue.is_held())
	assert_eq(_giant.anim_player.current_animation, &"entrance")
	_giant.play_anim(&"run")
	assert_false(tub.visible, "crushed at once")
	await wait_process_frames(20)
	assert_false(_giant.tongue.is_held())


func test_asleep_nothing_moves() -> void:
	Missions.load_state({"active": []})
	_giant = GIANT.instantiate()
	_root.add_child(_giant)
	await wait_process_frames(4)
	assert_false((_giant.get_node(^"WashTub") as Node3D).visible)
	assert_false(_giant.tongue.is_held())


func test_one_huge_blow_still_goes_through_every_phase() -> void:
	await _start()
	_calm()
	_giant.stats.current_health = 5.0
	_giant.state_machine.change_state(&"Chase")
	var turns: Array[StringName] = []
	_giant.state_machine.state_changed.connect(func(_from: State, to: State) -> void:
		if to.name in [&"Flood", &"Break"]:
			turns.append(to.name))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		_heal()
		return _giant.phase == 3 and _state(_giant) == &"Chase", 16.0))
	assert_eq(turns, [&"Flood", &"Break"] as Array[StringName])


func test_reset_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_giant.global_position = Vector3(3, 0, 3)
	_giant.reset_fight()
	_assert_fresh()
	assert_almost_eq(_giant.global_position.distance_to(Vector3.ZERO), 0.0, 0.05)


func test_reset_in_the_middle_of_a_move(move: Array = use_parameters([[&"Lash", 1, 1.4], [&"Wall", 1, 4.6], [&"Pounce", 3, 1.0], [&"Break", 2, 1.4], [&"Flood", 1, 1.6]])) -> void:
	await _start()
	_calm()
	_wall()
	_giant._risen = true
	_giant.phase = move[1]
	_giant.broken = move[1] == 3
	if move[0] == &"Wall":
		_giant.stats.current_health = _giant.phase_two_health
	_player.global_position = PARKED
	_giant.state_machine.change_state(move[0])
	await wait_seconds(move[2])
	assert_eq(_state(_giant), move[0])
	_giant.reset_fight()
	_assert_fresh()
	assert_false(_giant.marker.is_showing() and _giant.marker._elapsed < _giant.marker._hit_end)
	assert_false(_player in _giant.get_collision_exceptions())
	await wait_seconds(1.0)
	_assert_fresh()
	assert_true(_giant.body_shape.disabled, "only the tub is solid")
	assert_false(_giant.tub_shape.disabled)


func test_death_of_the_player_resets_and_frees_his_feet() -> void:
	await _start()
	_calm()
	_giant.phase = 2
	_giant.slime.pour(_player.global_position, _player.global_position, 3.0, 20.0)
	await wait_seconds(0.8)
	assert_lt(_player.walk_speed(), _player.stats._base[StatNames.MOVE_SPEED])
	_player.stats.take_damage(9999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _player.is_alive(), 1.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.is_alive(), _player.death_linger + 2.0))
	await wait_physics_frames(4)
	_assert_fresh()
	assert_eq(_player.walk_speed(), _player.stats._base[StatNames.MOVE_SPEED])


func test_slime_slows_and_never_hurts() -> void:
	await _start()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var free := _player.walk_speed()
	_heal()
	_giant.slime.pour(_player.global_position, _player.global_position, 2.0, 3.0)
	await wait_seconds(1.5)
	assert_almost_eq(_player.walk_speed(), free * (1.0 - _giant.slime_slow), 0.01)
	assert_eq(_hits.size(), 0)
	assert_eq(_giant.slime.find_children("*", "CollisionObject3D", true, false).size(), 0)
	_player.global_position += Vector3(4, 0, 0)
	await wait_physics_frames(3)
	assert_almost_eq(_player.walk_speed(), free, 0.01, "free beside it")
	await wait_seconds(2.0)
	assert_true(_giant.slime.is_dry(), "dries by itself")


func test_the_flood_falls_only_where_its_pools_will_be(on_wall: bool = use_parameters([true, false])) -> void:
	await _start()
	_calm()
	_camera()
	if on_wall:
		_wall()
	_giant._risen = true
	_giant.stats.current_health = _giant.phase_two_health
	_giant.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_instance_valid(_giant._spew), 9.0), "spews")
	var spew: Variant = _giant._spew
	assert_eq(_state(_giant), &"Wall" if on_wall else &"Flood")
	var born: Array[SlimeFloor.Pool] = []
	var early := 0
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 5500 and born.size() < spew._spots.size():
		await wait_physics_frames(1)
		for pool: SlimeFloor.Pool in _giant.slime._pools:
			if pool not in born:
				born.append(pool)
				early += 1 if spew._gushes[born.size() - 1].flight < 0.9 else 0
	assert_eq(born.size(), spew._spots.size())
	assert_eq(early, 0, "time to see it coming")
	for spot: Vector3 in spew._spots:
		assert_true(born.any(func(pool: SlimeFloor.Pool) -> bool: return pool.at.distance_to(Vector2(spot.x, spot.z)) < 0.01))
	var outside := 0
	for x in range(-24, 25):
		for z in range(-24, 25):
			var at := Vector2(x, z) * 0.5
			if _giant.slime.depth(at) > 0.0 and born.all(func(pool: SlimeFloor.Pool) -> bool: return pool.at.distance_to(at) > pool.size + 0.6):
				outside += 1
	assert_eq(outside, 0, "no slime between them")


func test_a_reset_takes_back_the_slime_in_the_air() -> void:
	await _start()
	_calm()
	_giant._risen = true
	_giant.stats.current_health = _giant.phase_two_health
	_giant.state_machine.change_state(&"Flood")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_instance_valid(_giant._spew) and _giant._spew._gushes.size() > 1, 3.0))
	_giant.reset_fight()
	await wait_seconds(2.5)
	assert_true(_giant.slime.is_dry())
	assert_false(is_instance_valid(_giant._spew))


func test_there_is_always_clean_ground() -> void:
	await _start()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for go in 6:
		seed(go)
		_giant.slime.clear()
		var spots := _giant.flood_spots()
		for spot in spots:
			assert_gt(Vector2(spot.x - _player.global_position.x, spot.z - _player.global_position.z).length(), 2.8, "never poured on him")
			_giant.slime.pour(Vector3(0, 0, -9), spot, 2.6, 20.0)
		for i in 9:
			var glob := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(1.0, _giant.arena_reach)
			_giant.slime.pour(glob, glob, SlimeGlob.POOL, 20.0)
		for pool in _giant.slime._pools:
			pool.age = 3.0
		var clean := 0
		var all := 0
		var farthest := 0.0
		for x in range(-10, 11):
			for z in range(-10, 11):
				var at := Vector2(x, z)
				if at.length() > _giant.arena_reach:
					continue
				all += 1
				var deep := _giant.slime.depth(at)
				clean += int(deep <= 0.0)
				farthest = maxf(farthest, deep)
		assert_gt(float(clean) / all, 0.45, "clean ground, try %d" % go)
		assert_lt(farthest, 2.7 + SlimeFloor.WOBBLES, "never far from it")


func test_tub_lash_hits_only_where_it_is_marked() -> void:
	await _start()
	_calm()
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var state: State = _giant.state_machine.current_state
	var marker := _giant.marker
	assert_true(await wait_until(func() -> bool: return state._step == 1, 2.0), "shut")
	assert_almost_eq((_giant.body_shape.shape as CapsuleShape3D).height, AkanameGiant.TUB_HEIGHT, 0.001)
	assert_true(marker.is_showing())
	assert_gt(marker._hit_start, 0.9, "long warning")
	assert_true(await wait_until(func() -> bool: return state._elapsed > 0.8, 2.0))
	var local := marker.global_transform.affine_inverse() * _player.global_position
	assert_lt(absf(local.x), 0.3, "aimed at him")
	_heal()
	await wait_seconds(0.6)
	assert_eq(_hits, [_giant.lash_attack.damage] as Array[float])
	assert_true(await wait_until(func() -> bool: return state._count == 1 and state._elapsed > 0.7, 3.0))
	_player.global_position += Vector3(2.0, 0, 0)
	_hits.clear()
	await wait_seconds(0.6)
	assert_eq(_hits.size(), 0, "a step aside is enough")


func test_the_drawn_tongue_ends_where_the_lash_ends() -> void:
	await _start()
	_calm()
	var camera := Camera3D.new()
	camera.position = Vector3(3, 3, 6)
	_root.add_child(camera)
	camera.make_current()
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var state: State = _giant.state_machine.current_state
	assert_true(await wait_until(func() -> bool: return state._hit and state._elapsed > 1.15, 4.0))
	var tip := Vector3.ZERO
	var line: PackedVector3Array = _giant.tongue._line
	tip = line[-1]
	var reach: float = _giant.lash_attack.near_edge + _giant.lash_attack.length
	var tub: Vector3 = _giant.global_position - _giant.global_basis.z * state.TUB_AHEAD
	assert_almost_eq(Vector2(tip.x - tub.x, tip.z - tub.z).length(), reach, 0.3, "from the middle of the tub")
	for point in line.slice(8):
		assert_gt(point.y, 0.04, "on the floor, not in it")


func test_globs_warn_then_land_where_marked(index: int = use_parameters([0, 1])) -> void:
	await _start()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_heal()
	var spot := _player.global_position + Vector3([1.3, 1.9][index], 0, 0)
	_giant.spit_at(Vector3(0, 2, 0), spot, 1.0)
	await wait_seconds(0.8)
	assert_eq(_hits.size(), 0)
	await wait_seconds(0.5)
	assert_eq(_hits.size(), 1 - index)
	assert_false(_giant.slime.is_dry())


func test_pounce_marks_both_landings_and_tires_him() -> void:
	await _start()
	_calm()
	_giant._risen = true
	_giant.phase = 3
	_giant.broken = true
	_giant.state_machine.change_state(&"Pounce")
	var state: State = _giant.state_machine.current_state
	for hop in 2:
		assert_true(_giant.marker.is_showing())
		assert_true(await wait_until(func() -> bool: return state._hop == 1, 2.0))
		var goal := _giant.marker.global_position
		_player.global_position = goal + Vector3(3.2, 0, 0)
		_hits.clear()
		assert_true(await wait_until(func() -> bool: return state._hop == 2, 2.0))
		assert_lt(_giant.horizontal_distance_to(goal), 0.1, "lands on its mark")
		await wait_seconds(0.3)
		assert_eq(_hits.size(), 0, "missed")
		assert_true(await wait_until(func() -> bool: return state._hop != 2, 2.0))
	assert_eq(state._hop, 3)
	assert_eq(_giant.anim_player.current_animation, &"stun")


func test_the_end_cleans_up() -> void:
	await _start()
	_calm()
	_giant.phase = 3
	_giant.slime.pour(Vector3(3, 0, 3), Vector3(3, 0, 3), 2.0, 60.0)
	_giant.spit_at(Vector3(0, 2, 0), Vector3(5, 0, 5), 1.0)
	var root := _root
	watch_signals(_giant)
	_giant.stats.take_damage(9999.0)
	assert_signal_emitted(_giant, "beaten")
	await wait_physics_frames(2)
	assert_eq(root.get_children().filter(func(node: Node) -> bool: return node is SlimeGlob).size(), 0)
	assert_false(_giant.slime.is_dry(), "dries, never blinks out")
	await wait_seconds(3.2)
	assert_true(_giant.slime.is_dry())
	assert_eq(Missions.step_number(&"foul_water"), 2)
	assert_false(_giant.has_method(&"save_state"), "nothing new saved")


func test_a_player_in_the_way_cannot_keep_him_from_the_wall() -> void:
	await _start()
	_calm()
	_wall()
	_giant._risen = true
	_giant.walls[0].position.z = -8.5
	_player.global_position = Vector3(0, 0.05, -1.4)
	_giant.stats.current_health = _giant.phase_two_health
	_giant.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		_heal()
		return _giant.global_position.y > 1.0, 6.0), "up the wall")
	assert_eq(_state(_giant), &"Wall")


func test_no_blow_counts_until_the_next_phase_has_begun() -> void:
	await _start()
	_calm()
	_giant.state_machine.change_state(&"Chase")
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for turn: Array in [[_giant.phase_two_health, 1, true], [_giant.phase_two_health, 2, false], [_giant.phase_three_health, 2, true], [_giant.phase_three_health, 3, false]]:
		_giant.stats.current_health = turn[0]
		_giant.phase = turn[1]
		await wait_physics_frames(2)
		assert_eq(_giant.hurtbox.ignores_hits, turn[2], "phase %d at %d" % [turn[1], turn[0]])


func test_the_hit_flash_never_lands_on_the_floor() -> void:
	await _start()
	_giant.slime.pour(Vector3(3, 0, 3), Vector3(3, 0, 3), 2.0, 10.0)
	var flash: HitFlashComponent = _giant.find_children("*", "HitFlashComponent", true, false)[0]
	flash.flash()
	assert_not_null(_giant._skin.material_overlay, "he flashes")
	assert_null(_giant.slime.material_overlay, "the slime sheet covers the whole floor")
	for mesh: MeshInstance3D in _giant.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			assert_lt(mesh.get_aabb().size.length(), 9.0, mesh.name)


func test_slime_left_after_a_reset_only_dries() -> void:
	await _start()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_giant.slime.pour(Vector3(3, 0, 3), Vector3(3, 0, 3), 2.0, 10.0)
	await wait_seconds(1.0)
	_giant.slime.clear()
	assert_true(_giant.slime.visible)
	assert_false(_giant.slime.holds(Vector3(3, 0, 3)), "no longer slows")
	await wait_seconds(2.0)
	assert_false(_giant.slime.visible)


func test_a_beaten_giant_leaves_nothing_in_the_frame_a_save_loads() -> void:
	_giant = GIANT.instantiate()
	_root.add_child(_giant)
	var before := _root.get_child_count()
	var slime := _giant.slime
	_giant.free()
	slime.free()
	await wait_process_frames(3)
	assert_eq(_root.get_child_count(), before - 1)


func _strike_at(spot: Vector3) -> float:
	var blow := HitboxComponent.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	(shape.shape as SphereShape3D).radius = 0.25
	blow.add_child(shape)
	blow.stats = _player.stats
	blow.damage_override = 15.0
	blow.collision_layer = 0
	blow.collision_mask = _player.hitbox.collision_mask
	_root.add_child(blow)
	blow.global_position = spot
	var before := _giant.stats.current_health
	blow.activate()
	await wait_physics_frames(8)
	blow.queue_free()
	return before - _giant.stats.current_health


func _camera() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(3, 3, 6)
	_root.add_child(camera)
	camera.make_current()


func test_in_the_tub_nothing_of_him_can_be_hurt() -> void:
	await _start()
	_calm()
	_camera()
	_player.hurtbox.monitorable = false
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var state: State = _giant.state_machine.current_state
	var full: float = _giant.stats.current_health
	assert_true(await wait_until(func() -> bool: return state._step == 1 and state._done, 5.0), "tongue out")
	var tub: HurtboxComponent = _giant.get_node(^"Flesh")._tub
	var sides: Transform3D = _giant.pose.tub_place()
	watch_signals(tub)
	for spot: Vector3 in [sides * Vector3(0.95, 0.4, 0.4), sides * Vector3(0.0, 0.4, -0.95), _giant.pose.head_now * Vector3(0.0, 0.5, 0.0), sides * Vector3(0.0, 0.4, -4.0)]:
		assert_eq(await _strike_at(spot), 0.0, str(spot))
	assert_signal_emitted(tub, "hit_ignored")
	assert_eq(_giant.stats.current_health, full)
	assert_true(_giant.ignores_blows(), "his bar shows it")
	assert_true(await wait_until(func() -> bool: return _state(_giant) == &"Stunned", 20.0), "comes out worn out")
	_player.global_position = _giant.global_position - _giant.global_basis.z * 1.8
	await wait_physics_frames(8)
	assert_false(_giant.ignores_blows())
	assert_gt(await _strike_at(_giant.global_position - _giant.global_basis.z + Vector3.UP * 0.9), 0.0, "now it counts")


func test_nothing_of_him_goes_under_the_floor_around_the_tub() -> void:
	await _start()
	_calm()
	_camera()
	_player.hurtbox.monitorable = false
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var lows := {"tongue": INF, "head": INF}
	_giant.tongue.modification_processed.connect(func() -> void:
		if _giant.pose.inside >= 1.0 or _giant.pose.inside == 0.0:
			lows.head = minf(lows.head, _giant.pose.head_now.origin.y)
			for joint in _giant.tongue.joints:
				if joint.y < lows.tongue:
					lows.tongue = joint.y
					lows.when = "%s %.2f in %.2f clip %.2f" % [_state(_giant), _giant.state_machine.current_state._elapsed, _giant.pose.inside, _giant.anim_player.current_animation_position])
	assert_true(await wait_until(func() -> bool: return _state(_giant) != &"Lash", 40.0), "he comes out again")
	assert_gt(lows.tongue, 0.03, str(lows))
	assert_gt(lows.head, 0.25)
	assert_almost_eq(_giant.pose.inside, 0.0, 0.2)


func test_he_draws_breath_and_the_glob_leaves_his_mouth() -> void:
	await _start()
	_calm()
	_wall()
	_camera()
	_giant._risen = true
	_giant.phase = 2
	_giant.state_machine.change_state(&"Wall")
	var state: State = _giant.state_machine.current_state
	assert_true(await wait_until(func() -> bool: return state._step == 5, 6.0), "spits")
	var most := [0.0]
	_giant.pose.modification_processed.connect(func() -> void: most[0] = maxf(most[0], _giant.pose.gulp))
	assert_true(await wait_until(func() -> bool: return not _giant.globs.is_empty(), 2.0))
	assert_gt(most[0], 0.7, "cheeks full first")
	assert_lt(_giant.globs[0]._from.distance_to(_giant.mouth()), 0.5)
	assert_almost_eq(_giant.globs[0]._mark.global_position.distance_to(_giant.globs[0]._to), 0.0, 0.05)


func test_dizzy_with_his_tub_he_is_hurt_from_the_front_and_the_sides(way: Vector3 = use_parameters([Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)])) -> void:
	await _start()
	_calm()
	_camera()
	_giant._risen = true
	_giant.stun_for(4.0)
	await wait_seconds(0.8)
	_player.global_position = way * 1.8 + Vector3.UP * 0.05
	await wait_physics_frames(6)
	assert_gt(await _strike_at(way * 1.0 + Vector3.UP * 0.9), 0.0)


func _in_the_tub() -> State:
	await _start()
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var state: State = _giant.state_machine.current_state
	assert_true(await wait_until(func() -> bool: return state._step == 1, 4.0), "strikes")
	return state


func test_a_blow_on_wood_stops_every_weapon(weapon: StringName = use_parameters([&"sword", &"axe", &"wooden_mallet", &"twin_sickles", &"naginata", &"oni_club", &"katana", &"destiny_sword", &"tanto", &""])) -> void:
	var state := await _in_the_tub()
	state._start_hide(99.0)
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	if weapon != &"":
		Inventory.add(weapon, 1)
		_player.equip(weapon)
	var tub: Vector3 = _giant.pose.tub_place().origin
	_player.global_position = tub + Vector3(0, 0.05, 1.45)
	await wait_physics_frames(10)
	var full: float = _giant.stats.current_health
	_player.spring_arm_pivot.rotation.y = _player.yaw_toward(tub)
	_player.state_machine.change_state(&"Attack")
	assert_true(await wait_until(func() -> bool: return _player.state_machine.current_state.name == &"Bounce", 1.5), "thrown back")
	assert_false(_player.slash_effect.trail.visible, "no slash through the wood")
	var touch := INF
	for point: Vector3 in BladePath.new(_player).at(_player.bounce_from):
		if point.y > 0.1 and point.y < 0.9:
			touch = minf(touch, Vector2(point.x - tub.x, point.z - tub.z).length())
	assert_between(touch, 0.65, 1.05, "stopped at the wood")
	var from := Engine.get_physics_frames()
	assert_true(await wait_until(func() -> bool: return _player.state_machine.current_state.name != &"Bounce", 1.5), "free again")
	assert_almost_eq((Engine.get_physics_frames() - from) / 60.0, 0.5, 0.1)
	assert_eq(_giant.stats.current_health, full)
	if weapon != &"":
		_player.unequip_item(weapon)


func test_a_blow_on_the_tub_pushes_the_player_back_but_never_off_a_ledge() -> void:
	await _in_the_tub()
	_giant.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var tub: Vector3 = _giant.pose.tub_place().origin
	_player.global_position = tub + Vector3(0, 0.05, 1.7)
	await wait_physics_frames(10)
	_player.state_machine.change_state(&"Attack")
	_giant.tub_struck(tub + Vector3(0, 0.4, 0.95))
	await wait_seconds(0.6)
	var pushed := _player.global_position.z - tub.z - 1.7
	assert_between(pushed, 0.25, 1.0)
	_player.global_position = Vector3(0, 0.05, 79.6)
	await wait_physics_frames(10)
	_player.state_machine.change_state(&"Attack")
	_giant.tub_struck(Vector3(0, 0.4, 78.8))
	await wait_seconds(0.6)
	assert_almost_eq(_player.global_position.z, 79.6, 0.05, "edge of the world")


func test_a_parry_drives_him_out_of_the_tub() -> void:
	var state := await _in_the_tub()
	_giant._on_hit_parried(null)
	assert_eq(_state(_giant), &"Lash")
	assert_eq(state._step, 5)
	assert_true(await wait_until(func() -> bool: return _state(_giant) == &"Stunned", 4.0), "out and dizzy")


func test_the_tub_never_holds_him_for_good() -> void:
	var state := await _in_the_tub()
	_player.hurtbox.monitorable = false
	_player.global_position = Vector3(0, 0.05, 18)
	assert_true(await wait_until(func() -> bool: return _state(_giant) != &"Lash", 40.0), "stands up by himself")
	assert_lt(_giant.distance_to_player(), 12.0, "came along in his tub")
	assert_almost_eq((_giant.body_shape.shape as CapsuleShape3D).height, _giant._body_height, 0.001)


func test_the_player_dies_and_comes_back_while_he_is_in_the_tub() -> void:
	var state := await _in_the_tub()
	_player.stats.take_damage(9999.0)
	await wait_physics_frames(6)
	assert_eq(_state(_giant), &"Lash", "stays in his tub")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.is_alive(), _player.death_linger + 3.0))
	await wait_physics_frames(4)
	_assert_fresh()
	assert_false(state.is_shut() and _state(_giant) == &"Lash")
	_player.global_position = Vector3(0, 0.05, 5)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_giant) == &"Lash" and state._step == 1, 8.0), "fights again")


func test_blows_count_exactly_when_the_bar_is_free() -> void:
	await _start()
	_calm()
	_giant._risen = true
	_giant.state_machine.change_state(&"Lash")
	var wrong := 0
	var shut := 0
	_player.hurtbox.monitorable = false
	for i in 2400:
		await wait_physics_frames(1)
		if _state(_giant) == &"Stunned":
			break
		var tubbed: bool = _giant.pose.inside > 0.5
		shut += 1 if tubbed else 0
		wrong += 1 if tubbed != _giant.ignores_blows() else 0
	assert_eq(_state(_giant), &"Stunned")
	assert_gt(shut, 100)
	assert_lt(wrong, 3)
	assert_false(_giant.ignores_blows(), "open again")


func test_the_first_jumps_without_the_tub_belong_to_the_change() -> void:
	await _start()
	_calm()
	_giant.phase = 2
	_giant.stats.current_health = _giant.phase_three_health
	_giant.state_machine.change_state(&"Break")
	assert_true(await wait_until(func() -> bool:
		_heal()
		return _state(_giant) == &"Pounce", 8.0), "jumps at once")
	assert_true(_giant.ignores_blows())
	assert_true(await wait_until(func() -> bool:
		_heal()
		return _state(_giant) == &"Attack", 8.0), "one lash after the first jump")
	assert_eq(_giant.current_attack.anim, &"tongue_whip_double")
	assert_true(_giant.ignores_blows())
	assert_true(await wait_until(func() -> bool:
		_heal()
		return _state(_giant) == &"Stunned", 8.0), "pants")
	assert_false(_giant.ignores_blows())
	_giant.state_machine.change_state(&"Chase")
	_giant.state_machine.change_state(&"Pounce")
	assert_false(_giant.ignores_blows(), "later jumps can be answered")


func test_the_tongue_lies_on_its_mark_while_the_hero_runs(attack: String = use_parameters(["giant_whip", "giant_double_whip"])) -> void:
	await _start()
	_calm()
	_camera()
	_giant._risen = true
	_giant.phase = 3
	_giant.broken = true
	_player.stats.set_current(100.0, 100.0)
	_giant.use_attack(load("res://characters/enemies/akaname_giant/%s.tres" % attack))
	_giant.state_machine.change_state(&"Attack")
	var state: State = _giant.state_machine.current_state
	var seen := {"off": 0.0, "far": INF, "hits": 0}
	_giant.tongue.modification_processed.connect(func() -> void:
		if _state(_giant) != &"Attack":
			return
		var angle: float = _giant.get_physics_process_delta_time() * 0.8
		_player.global_position = _player.global_position.rotated(Vector3.UP, angle)
		if not state._hit_active or state._elapsed < state._windows[state._hit].x + 0.07:
			return
		seen.hits = maxi(seen.hits, state._hit + 1)
		var into := Transform3D(Basis(Vector3.UP, _giant.marker.global_rotation.y), _giant.marker.global_position).affine_inverse()
		for joint in _giant.tongue.joints.slice(4):
			seen.off = maxf(seen.off, absf((into * joint).x))
		seen.far = minf(seen.far, -(into * _giant.tongue.joints[-1]).z))
	assert_true(await wait_until(func() -> bool: return state._hit == state._windows.size() or _state(_giant) != &"Attack", 4.0))
	assert_eq(seen.hits, state._windows.size())
	assert_lt(seen.off, state._attack.width / 2.0, "nothing beside the mark")
	assert_gt(seen.far, 8.4, "out to its end")


func test_a_blow_on_the_shut_tub_brings_out_the_chains() -> void:
	var state := await _in_the_tub()
	state._start_hide(99.0)
	watch_signals(_giant)
	assert_false(_giant._chains.visible)
	_giant.tub_struck(_giant.pose.tub_place().origin + Vector3(0, 0.4, 0.95))
	await wait_process_frames(3)
	assert_true(_giant._chains.visible)
	assert_signal_emit_count(_giant, "blow_refused", 1)
	_giant.reset_fight()
	await wait_process_frames(3)
	assert_false(_giant._chains.visible, "gone with the tub")


func test_he_goes_from_licking_straight_into_the_shut_tub() -> void:
	await _start()
	assert_true(await wait_until(func() -> bool: return _state(_giant) == &"Lash", 2.0))
	var state: State = _giant.state_machine.current_state
	assert_eq(state._step, 3, "he does not stand up first")
	assert_true(_giant.ignores_blows())
	assert_true(await wait_until(func() -> bool: return state._step == 1, 6.0), "and strikes")


func _from_tub() -> float:
	var off := (_player.global_position - _giant.pose.tub_place().origin) * Vector3(1.0, 0.0, 1.0)
	return off.length()


func test_nobody_stands_in_the_tub_he_sleeps_in() -> void:
	await _start(0, [])
	assert_eq(_state(_giant), &"Idle", "asleep")
	assert_gt(_giant.pose.inside, 0.5)
	_player.global_position = _giant.pose.tub_place().origin + Vector3.UP * 0.05
	await wait_physics_frames(30)
	assert_gt(_from_tub(), 1.0, "out of it")
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 40:
		_player.velocity = (_giant.pose.tub_place().origin - _player.global_position).normalized() * 5.0
		_player.move_and_slide()
		await wait_physics_frames(1)
	assert_gt(_from_tub(), 0.95, "and not in again")


func test_the_tub_never_falls_over_the_hero(at: Vector3 = use_parameters([Vector3(0, 0.05, -0.9), Vector3(0.4, 0.05, -1.2)])) -> void:
	await _start()
	_giant.play_anim(&"run")
	_giant.state_machine.change_state(&"Chase")
	_player.global_position = _giant.global_transform * at
	_giant.state_machine.change_state(&"Lash")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _giant.pose.inside > 0.9, 4.0), "he hides")
	await wait_physics_frames(15)
	assert_gt(_from_tub(), 1.0, "beside it")


func test_beside_a_wall_the_tub_pushes_him_out_along_it() -> void:
	await _start(0, [])
	var middle := _giant.pose.tub_place().origin
	_add_box(middle + Vector3(0.0, 1.0, -1.3), Vector3(6.0, 2.0, 0.6))
	await wait_physics_frames(2)
	_player.global_position = middle + Vector3(0.0, 0.05, -0.6)
	await wait_physics_frames(60)
	assert_gt(_from_tub(), 0.95, "not held between them")


func test_broken_planks_slide_away_from_his_feet() -> void:
	await _start(0, [])
	_giant.throw_planks(Vector3(0, 1.0, 5), Vector3.ZERO, 6, 1.0, Color.WHITE)
	var planks := _root.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D and node.mesh is ArrayMesh)
	assert_eq(planks.size(), 6)
	await wait_seconds(1.6)
	for plank: MeshInstance3D in planks.slice(0, 3):
		if is_instance_valid(plank) and plank.global_position.y < 0.2:
			_player.global_position = Vector3(plank.global_position.x + 0.05, 0.05, plank.global_position.z)
			await wait_process_frames(12)
			if is_instance_valid(plank):
				var off := plank.global_position - _player.global_position
				off.y = 0.0
				assert_gt(off.length(), 0.25, "aside")


func test_pieces_of_the_burst_tub_slide_away_from_his_feet() -> void:
	await _start()
	await _to_phase(2)
	_giant.stats.current_health = _giant.phase_three_health - 1.0
	_giant.state_machine.change_state(&"Break")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _giant.broken, 4.0))
	var pieces := _giant._pieces.filter(func(piece: Node) -> bool: return String(piece.name).begins_with("tub_piece"))
	var low := func(piece: MeshInstance3D) -> bool: return (piece.global_transform * piece.get_aabb().get_center()).y < 0.5
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return pieces.any(low), 3.0), "one lands")
	var piece: MeshInstance3D = pieces.filter(low)[0]
	_player.global_position = piece.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(0.05, 0.05, 0.0)
	await wait_process_frames(10)
	assert_true(piece.visible)
	assert_gt(((piece.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)).length(), 0.5, "aside")
