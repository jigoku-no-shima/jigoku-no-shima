extends "res://dev/test/ending_yard.gd"

const Puddle := preload("res://characters/enemies/akaname_giant/giant_puddle.gd")


func _puddles() -> Array[Node]:
	return _root.get_children().filter(func(node: Node) -> bool: return node is Puddle)


func _bursts() -> int:
	return _root.get_children().filter(func(node: Node) -> bool: return node is DeathBurst and (node as Node3D).global_position.length() < 2.0).size()


func _wait_dry() -> int:
	var bursts := 0
	var end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < end and (is_instance_valid(_boss) or not _puddles().is_empty()):
		await get_tree().process_frame
		bursts = maxi(bursts, _bursts())
	return bursts


func _to(seconds: float) -> void:
	await _start(GIANT)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	var ending: BossEnding = _root.get_node(^"BossEnding")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending.time >= seconds, 10.0))


func test_he_melts_in_the_scene_and_the_floor_dries() -> void:
	await _to(6.0)
	assert_eq(_puddles().size(), 1)
	assert_eq(Inventory.count(&"giant_tongue"), 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 6.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 0.5), "he is gone as the scene ends")
	assert_eq(_puddles().size(), 1, "still wet")
	assert_eq(_puddles()[0].find_children("*", "CollisionObject3D", true, false).size(), 0)
	_player.global_position = (_puddles()[0] as Node3D).global_position + Vector3.UP * 0.05
	await wait_physics_frames(20)
	assert_almost_eq(_player.global_position.y, 0.0, 0.03, "stands on the floor")
	assert_eq(await _wait_dry(), 0, "no burst")
	assert_eq(_puddles().size(), 0)


func test_no_scene_he_melts_all_the_same() -> void:
	await _start(GIANT)
	_beat()
	_player.stats.take_damage(99999.0)
	await wait_physics_frames(10)
	assert_false(_scene.is_playing())
	assert_eq(await _wait_dry(), 0, "no burst")
	assert_false(is_instance_valid(_boss))
	assert_eq(_puddles().size(), 0)
	assert_true(Missions.is_processing())


func test_stopped_early_he_still_goes(seconds: float = use_parameters([0.3, 2.8, 5.0])) -> void:
	await _to(seconds)
	_scene._skipped = true
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 5.0))
	await _assert_free()
	assert_eq(await _wait_dry(), 0, "no burst")
	assert_false(is_instance_valid(_boss))
	assert_eq(_puddles().size(), 0)


func test_leaving_while_he_melts() -> void:
	await _to(5.5)
	_root.queue_free()
	await wait_process_frames(3)
	assert_engine_error_count(0)
	assert_true(Missions.is_processing())
	assert_eq(Inventory.count(&"giant_tongue"), 1)


func test_saved_while_he_melts() -> void:
	await _start(GIANT)
	var world: Node = load("res://systems/world_state/world_state.gd").new()
	_root.add_child(world)
	await wait_physics_frames(2)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _puddles().is_empty(), 10.0))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.save_state()))
	assert_eq(saved["beaten"].size(), 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 10.0))
	await _wait_dry()
	assert_eq(world.save_state()["beaten"], saved["beaten"])
	var again: Boss = GIANT.instantiate()
	_root.add_child(again)
	(again as ArenaBoss).remove_beaten()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(again))
	assert_eq(_puddles().size(), 0)
