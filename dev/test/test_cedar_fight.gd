extends "res://dev/test/boss_yard.gd"

const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const NEW_ATTACKS: Array[Array] = [[&"rootRun", &"rootChase"], [&"thornFan", &"gale"], [&"lunge", &"pulse"]]

var _player: Player
var _cedar: CedarBoss


func _start(awake := true) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 5)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	Missions.load_state({"active": ["sticky_situation"] if awake else [], "steps": {"sticky_situation": 1}})
	_cedar = await _spawn(CEDAR, Vector3.ZERO)


func _to_phase(phase: int) -> void:
	for health: float in [_cedar.phase_two_health, _cedar.phase_three_health].slice(0, phase - 1):
		_cedar.stats.current_health = health - 1.0
		_cedar.state_machine.change_state(&"Chase")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) == &"Shift", 4.0), "turns")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) != &"Shift", 6.0), "turned")
	assert_eq(_cedar.phase, phase)


func _assert_fresh() -> void:
	assert_eq(_state(_cedar), &"Idle")
	assert_eq(_cedar.phase, 1)
	assert_eq(_cedar.stats.current_health, _cedar.stats.get_stat(StatNames.MAX_HEALTH))
	assert_null(_cedar.thorns)
	assert_eq(_cedar.look.wither, 0.0)
	assert_eq(_cedar.look.open, 0.0)
	assert_eq(_cedar._strikes.size() + _cedar._cues.size(), 0)
	assert_false(_cedar.hurtbox.ignores_hits)
	assert_false(_cedar.heart_open)


func test_every_attack_has_its_clip_and_every_phase_its_own() -> void:
	await _start()
	for i in 3:
		for attack: StringName in CedarBoss.NEAR_ATTACKS[i] + CedarBoss.FAR_ATTACKS[i]:
			_cedar.use_attack(attack)
			assert_true(_cedar.has_anim(_cedar.clip()), attack)
			var lasts: float = _cedar.anim_player.get_animation(_cedar.clip()).length / _cedar.clip_pace()
			if attack == CedarBoss.ROOT_RUN:
				lasts = 1.3 / _cedar.clip_pace() + CedarBoss.REPLANT_AFTER + _cedar.anim_player.get_animation(CedarBoss.REPLANT).length / CedarBoss.REPLANT_PACE
			assert_gt(lasts, _cedar.attack_duration - 0.1, attack)
		for attack: StringName in NEW_ATTACKS[i]:
			assert_true(attack in CedarBoss.NEAR_ATTACKS[i] or attack in CedarBoss.FAR_ATTACKS[i], attack)
	for clip in [&"tend", &"entrance", &"wither", &"tear", &"walk", &"take", &"replant"]:
		assert_true(_cedar.has_anim(clip), clip)


func test_tends_his_sapling_outside_a_fight() -> void:
	await _start(false)
	assert_eq(_cedar.anim_player.current_animation, &"tend")
	_cedar.play_anim(&"run")
	_cedar.play_anim(&"idle")
	assert_eq(_cedar.anim_player.current_animation, &"idle")
	_cedar.reset_fight()
	assert_eq(_cedar.anim_player.current_animation, &"tend", "back to it after a fight")


func test_one_huge_blow_still_goes_through_both_changes() -> void:
	await _start()
	_cedar.stats.current_health = 5.0
	_cedar.state_machine.change_state(&"Chase")
	var turns: Array[int] = []
	_cedar.state_machine.state_changed.connect(func(_from: State, to: State) -> void:
		if to.name == &"Shift":
			turns.append(_cedar.phase))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cedar.phase == 3 and _state(_cedar) != &"Shift", 12.0))
	assert_eq(turns, [2, 3] as Array[int])
	assert_eq(_cedar.look.open, 1.0)
	assert_eq(_cedar.look.wither, 1.0)


func test_cannot_be_hurt_while_he_changes() -> void:
	await _start()
	_cedar.stats.current_health = _cedar.phase_two_health - 1.0
	_cedar.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) == &"Shift", 4.0))
	assert_true(_cedar.hurtbox.ignores_hits)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) != &"Shift", 6.0))
	assert_false(_cedar.hurtbox.ignores_hits)


func test_reset_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_cedar.use_attack(&"thornFan")
	_cedar.state_machine.change_state(&"Idle")
	_cedar.state_machine.change_state(&"Attack")
	await wait_physics_frames(10)
	assert_gt(_cedar._strikes.size(), 0)
	_cedar.global_position = Vector3(3, 0, 3)
	_cedar.reset_fight()
	_assert_fresh()
	assert_almost_eq(_cedar.global_position.distance_to(Vector3.ZERO), 0.0, 0.01)
	await wait_seconds(1.2)
	assert_eq(_root.get_children().filter(func(node: Node) -> bool: return node is ThornRing).size(), 0)


func test_reset_in_the_middle_of_a_change() -> void:
	await _start()
	await _to_phase(2)
	_cedar.stats.current_health = _cedar.phase_three_health - 1.0
	_cedar.state_machine.change_state(&"Idle")
	_cedar.state_machine.change_state(&"Shift")
	await wait_seconds(2.6)
	assert_gt(_cedar.look.open, 0.0)
	_cedar.reset_fight()
	await wait_seconds(0.6)
	assert_eq(_cedar.look.open, 0.0, "no tween opens him again")
	assert_eq(_cedar.phase, 1)


func test_thorns_only_sting_and_never_block() -> void:
	await _start()
	await _to_phase(2)
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var ring := _cedar.thorns
	assert_true(ring.grown)
	assert_gt(ring.inner, 7.0, "room to fight")
	assert_eq(ring.find_children("*", "CollisionObject3D", true, false).size(), 0, "nothing solid")
	_player.stats.set_current(100.0, 100.0)
	_player.global_position = Vector3(ring.inner - 0.4, 0.05, 0)
	await wait_seconds(1.3)
	assert_eq(_player.stats.current_health, 100.0, "safe inside")
	_player.global_position = Vector3(ring.inner + 0.8, 0.05, 0)
	await wait_seconds(0.4)
	assert_eq(_player.stats.current_health, 100.0 - ring.damage, "stung once")


func test_marked_ground_is_exactly_what_hits() -> void:
	await _start()
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var tries := {CedarStrike.Kind.DISC: [Vector2(3, 0), Vector3(2.7, 0, 0), Vector3(3.4, 0, 0)], CedarStrike.Kind.RING: [Vector2(3, 6), Vector3(0, 0, 4), Vector3(0, 0, 2.6)], CedarStrike.Kind.STRIP: [Vector2(2, 9), Vector3(0.8, 0, -8), Vector3(1.4, 0, -8)]}
	for kind: CedarStrike.Kind in tries:
		for index in [1, 2]:
			_player.global_position = tries[kind][index] + Vector3.UP * 0.02
			_player.velocity = Vector3.ZERO
			assert_true(await wait_until(_player.is_on_floor, 1.0))
			_player.stats.set_current(100.0, 100.0)
			_cedar._land(_cedar.add_strike(kind, 0.1, Transform3D.IDENTITY, tries[kind][0], 10.0))
			assert_eq(_player.stats.current_health, 90.0 if index == 1 else 100.0, "%d %d" % [kind, index])
			await wait_seconds(0.4)


func test_heart_takes_more_from_the_front() -> void:
	await _start()
	await _to_phase(3)
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_cedar.rotation.y = 0.0
	var lost: Array[float] = []
	for spot in [Vector3(0, 0.05, -2.5), Vector3(0, 0.05, 2.5)]:
		_player.global_position = _cedar.global_position + spot
		await wait_physics_frames(3)
		_cedar.stats.current_health = 80.0
		_cedar.hurtbox.take_hit(20.0, _player.global_position)
		lost.append(80.0 - _cedar.stats.current_health)
	assert_almost_eq(lost[0], 28.0, 0.01)
	assert_almost_eq(lost[1], 15.0, 0.01)


func test_heart_beats_faster_as_he_weakens_and_stops_with_him() -> void:
	await _start()
	await _to_phase(3)
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_cedar._on_hit_received(1.0)
	var calm := _cedar.look.beat_rate
	assert_gt(calm, 0.0)
	_cedar.stats.current_health = 9.0
	_cedar._on_hit_received(1.0)
	assert_gt(_cedar.look.beat_rate, calm * 1.8)
	_cedar.reset_fight()
	assert_eq(_cedar.look.beat_rate, 0.0)


func test_later_phases_warn_longer_and_strike_as_fast() -> void:
	await _start()
	for attack: StringName in CedarBoss.LATE_WARNINGS:
		_cedar.phase = 1
		_cedar.use_attack(attack)
		var early := [_cedar.attack_duration, _cedar.attack_hit_start, _cedar.attack_hit_end]
		_cedar.phase = 3
		_cedar.use_attack(attack)
		assert_gt(_cedar.attack_duration, early[0] + 0.1, attack)
		if attack != &"pulse":
			assert_gt(_cedar.attack_hit_start, early[1] + 0.1, attack)
			assert_almost_eq(_cedar.attack_hit_end - _cedar.attack_hit_start, early[2] - early[1], 0.02, attack)
		_cedar.begin_attack()
		_cedar.play_anim(_cedar.clip(), 0.0, _cedar.warning_pace())
		assert_lt(_cedar.anim_player.get_playing_speed(), _cedar.clip_pace(), attack)
		_cedar._quicken()
		assert_almost_eq(_cedar.anim_player.get_playing_speed(), _cedar.clip_pace(), 0.001, attack)
		_cedar.clear_strikes()


func test_walks_round_his_sapling() -> void:
	var sapling := Node3D.new()
	sapling.name = "Sapling"
	sapling.position = Vector3(0.1, 0, 3.0)
	_root.add_child(sapling)
	await _start()
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var goal := Vector3(0, 0, 7)
	var closest := 99.0
	for i in 400:
		_cedar.move_toward_point(goal, 3.5)
		_cedar.move_and_slide()
		closest = minf(closest, _cedar.horizontal_distance_to(sapling.global_position))
		if _cedar.horizontal_distance_to(goal) < 1.0:
			break
		await wait_physics_frames(1)
	assert_gt(closest, 1.5, "keeps off it")
	assert_lt(_cedar.horizontal_distance_to(goal), 1.0, "gets past it")


func test_killing_him_in_the_last_phase_ends_it() -> void:
	await _start()
	await _to_phase(3)
	_cedar.stats.take_damage(999.0)
	assert_eq(_state(_cedar), &"Dead")
	assert_true(Missions.is_done(&"sticky_situation"))
	assert_null(_cedar.thorns)
	assert_eq(_cedar._strikes.size(), 0)
	var cedar: WeakRef = weakref(_cedar)
	_cedar = null
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		get_tree().paused = false
		return cedar.get_ref() == null, 6.0), "gone")


func test_nothing_new_is_saved() -> void:
	await _start()
	await _to_phase(2)
	assert_eq(_cedar.save_state().keys(), ["dormant_talks"])


func test_trees_lean_and_come_back() -> void:
	var trees := Node3D.new()
	trees.name = "Trees"
	_root.add_child(trees)
	var tree := StaticBody3D.new()
	var model := Node3D.new()
	model.name = "Model"
	tree.add_child(model)
	tree.position = Vector3(12, 0, 0)
	trees.add_child(tree)
	await _start()
	_cedar.trees.lean = 1.0
	await wait_physics_frames(5)
	assert_lt(model.global_basis.y.x, -0.1, "leans to the player")
	_cedar.free()
	assert_true(model.transform.is_equal_approx(Transform3D.IDENTITY), "stands up again")


func test_trees_and_earth_rest_after_a_fight_and_move_again_in_the_next() -> void:
	await _start()
	var heap: MeshInstance3D = _cedar.rooted._heaps[0][0]
	for i in 2:
		_cedar.state_machine.change_state(&"Idle")
		_cedar.state_machine.change_state(&"Chase")
		await wait_seconds(2.6)
		assert_almost_eq(_cedar.trees.lean, 1.0, 0.01)
		assert_almost_eq(heap.scale, CedarBoss.Rooted.BROKEN, Vector3.ONE * 0.01)
		_cedar.reset_fight()
		_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
		await wait_seconds(2.8)
		assert_almost_eq(_cedar.trees.lean, 0.0, 0.01)
		assert_almost_eq(heap.scale, CedarBoss.Rooted.heap_size(0), Vector3.ONE * 0.01)
		_cedar.state_machine.process_mode = Node.PROCESS_MODE_INHERIT


func test_leaving_during_a_change_resets_him() -> void:
	await _start()
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	(shape.shape as CylinderShape3D).radius = 9.75
	(shape.shape as CylinderShape3D).height = 12.0
	arena.add_child(shape)
	_root.add_child(arena)
	_cedar.arena = arena
	_cedar.leave_grace = 0.3
	_cedar.stats.current_health = _cedar.phase_two_health - 1.0
	_cedar.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) == &"Shift", 4.0))
	_player.global_position = Vector3(40, 0.05, 0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_cedar) == &"Idle", 1.0))
	_assert_fresh()


func test_only_his_body_flashes_and_not_the_earth_around_him() -> void:
	await _start()
	await wait_physics_frames(5)
	var heaps := _cedar.find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool: return mesh.material_override == preload("res://characters/enemies/cedar/sapling.gd").EARTH and mesh.top_level)
	assert_gt(heaps.size(), 5, "heaps lie there")
	(_cedar.find_children("*", "HitFlashComponent", true, false)[0] as HitFlashComponent).flash()
	assert_not_null(_cedar.look._body.material_overlay, "he flashes")
	for heap: MeshInstance3D in heaps:
		assert_null(heap.material_overlay, "earth does not")
