extends "res://dev/test/combat_yard.gd"

const ALL: Array[PackedScene] = [GOZU, MEZU, CEDAR, ENMA, GIANT]
const LAST_ONES: Array[StringName] = [&"Shift", &"Flood", &"Wall", &"Break"]

var _lens := 0.0


func _face(kind: PackedScene) -> Boss:
	var boss := await _begin(kind, Vector3(0, 0.05, 2), CEDAR_WAKES if kind == CEDAR else ENMA_WAKES if kind == ENMA else {})
	if boss is AkanameGiant:
		boss._lash_at = INF
	_player.set_checkpoint(Vector3(0, 0.05, 30))
	_player.stats.set_current(9999.0, 100.0)
	_lens = _player.camera.fov
	boss.state_machine.change_state(&"Idle")
	boss.state_machine.change_state(&"Chase")
	return boss


func _strike(boss: Boss, damage: float) -> void:
	_player.hitbox._targets_hit.clear()
	_player.hitbox.damage_override = damage + boss.armor
	_player.hitbox.strike(boss.hurtbox)


func _cross(boss: Boss, border := 2, below := 0.0) -> void:
	boss.stats.current_health = float(boss.get(&"phase_two_health" if border == 2 else &"phase_three_health")) + 1.0
	boss.hurtbox.ignores_hits = false
	_strike(boss, 5.0 + below)


func _assert_normal() -> void:
	assert_eq(Engine.time_scale, 1.0, "normal speed")
	assert_almost_eq(_player.camera.fov, _lens, 0.01, "own view")
	assert_eq(get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(layer: CanvasLayer) -> bool: return layer.layer == -1 and not layer.is_queued_for_deletion()).size(), 0, "nothing over the picture")


func _changed(boss: Boss, to: int) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		_player.stats.set_current(9999.0, 100.0)
		return boss.get(&"phase") == to, 30.0), "phase %d comes" % to)


func test_the_blow_comes_before_every_change(kind: PackedScene = use_parameters(ALL)) -> void:
	var boss := await _face(kind)
	for to: int in [boss.get(&"phase") + 1, 3]:
		if boss.get(&"phase") == 3:
			continue
		await Fixtures.wait_for(get_tree(), func() -> bool: return boss.state_machine.current_state.name in [&"Chase", &"Attack"], 30.0)
		_cross(boss, to)
		assert_lt(Engine.time_scale, 0.1, "time is held")
		assert_true(boss.is_blown())
		var left := boss.stats.current_health
		_strike(boss, 50.0)
		assert_eq(boss.stats.current_health, left, "the second hit of that frame does not count")
		var seen: Array[StringName] = []
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
			var state := boss.state_machine.current_state.name
			if state not in seen:
				seen.append(state)
			return state in LAST_ONES, 8.0), "changes, %s" % [seen])
		assert_has(seen, &"Struck", "he reels first")
		_assert_normal()
		await _changed(boss, to)


func test_one_huge_hit_past_a_whole_phase(kind: PackedScene = use_parameters(ALL)) -> void:
	var boss := await _face(kind)
	if boss.get(&"phase") == 3:
		return
	_cross(boss, 2, float(boss.get(&"phase_two_health")) - float(boss.get(&"phase_three_health")) + 10.0)
	await _changed(boss, 3)
	await wait_physics_frames(5)
	_assert_normal()


func test_dying_in_the_middle(kind: PackedScene = use_parameters(ALL)) -> void:
	var boss := await _face(kind)
	_cross(boss)
	await wait_physics_frames(3)
	_player.stats.set_current(1.0, 100.0)
	_player.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Engine.time_scale == 1.0, 4.0))
	assert_true(await Fixtures.wait_for(get_tree(), _player.is_alive, 12.0), "wakes up")
	await wait_physics_frames(5)
	_assert_normal()
	assert_false(boss.is_blown())
	assert_eq(boss.stats.current_health, boss.stats.get_stat(StatNames.MAX_HEALTH))
	boss.state_machine.change_state(&"Idle")
	_player.global_position = Vector3(0, 0.05, 2)
	boss.state_machine.change_state(&"Chase")
	_cross(boss, boss.get(&"phase") + 1)
	assert_true(boss.is_blown(), "it comes again in the next fight")


func test_a_pause_lets_time_go(kind: PackedScene = use_parameters([GOZU, GIANT])) -> void:
	var boss := await _face(kind)
	_cross(boss)
	await get_tree().process_frame
	get_tree().paused = true
	assert_eq(Engine.time_scale, 1.0)
	await get_tree().create_timer(0.5).timeout
	assert_eq(boss.get(&"phase"), 1)
	get_tree().paused = false
	await _changed(boss, 2)
	_assert_normal()


func test_leaving_in_the_middle() -> void:
	var boss := await _face(GOZU)
	_cross(boss)
	await get_tree().process_frame
	assert_lt(Engine.time_scale, 1.0)
	_root.free()
	assert_eq(Engine.time_scale, 1.0)


func test_a_reset_in_the_middle(kind: PackedScene = use_parameters(ALL)) -> void:
	var boss := await _face(kind)
	_cross(boss)
	await wait_physics_frames(2)
	boss.reset_fight()
	_assert_normal()
	assert_eq(boss.state_machine.current_state.name, &"Idle")


func test_killed_in_the_middle_of_it() -> void:
	var boss := await _face(MEZU)
	_cross(boss)
	await wait_physics_frames(2)
	boss.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(boss) or not boss.is_blown(), 3.0))
	await wait_seconds(2.5)
	_assert_normal()
