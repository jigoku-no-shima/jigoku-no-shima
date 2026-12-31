extends "res://dev/test/ending_yard.gd"


func test_every_boss_plays_his_ending_and_leaves_nothing(kind: PackedScene = use_parameters(ALL)) -> void:
	await _start(kind)
	var id := _boss.drop_item_id
	_beat()
	assert_eq(Inventory.count(id), 1, "in the bag at once")
	assert_false(Missions.is_processing(), "missions wait")
	await _play_through()
	await _assert_free()
	assert_eq(Inventory.count(id), 1, "given once")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 6.0), "he is gone")


func test_no_ending_can_be_skipped(kind: PackedScene = use_parameters(ALL)) -> void:
	await _start(kind)
	var id := _boss.drop_item_id
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	Input.action_press(&"ui_accept")
	assert_false(_scene._skip.visible, "no hint for what does not work")
	assert_false(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 2.5), "plays on")
	Input.action_release(&"ui_accept")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))
	await _assert_free()
	assert_eq(Inventory.count(id), 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 6.0), "he is gone")


func test_leaving_the_game_in_the_scene_starts_nothing_new(left: Array = use_parameters(LEAVING)) -> void:
	await _start(left[0])
	var id := _boss.drop_item_id
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	var ending: BossEnding = _root.get_node(^"BossEnding")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending.time >= left[1], 6.0))
	assert_true(ending._playing)
	_root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_engine_error_count(0, "nothing new in a scene that goes away")
	assert_true(Missions.is_processing())
	assert_eq(Inventory.count(id), 1)


func test_nothing_hurts_him_and_he_stands_on_the_ground(kind: PackedScene = use_parameters(ALL)) -> void:
	await _start(kind, Vector3(0, 6.0, 9))
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var health := _player.stats.current_health
	assert_almost_eq(_player.global_position.y, 0.0, 0.1, "on the ground")
	var gap := _player.global_position.distance_to(_boss.global_position)
	assert_between(gap, 3.0, 6.0, "near him")
	assert_true(get_tree().paused)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))
	assert_eq(_player.stats.current_health, health)


func test_a_player_dying_in_the_same_moment_gets_no_scene() -> void:
	await _start(GOZU)
	_beat()
	_player.stats.take_damage(99999.0)
	await wait_physics_frames(10)
	assert_false(_scene.is_playing())
	assert_false(_scene.is_waiting())
	assert_true(Missions.is_processing())
	assert_false(_root.has_node(^"BossEnding"))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 6.0))


func test_a_dead_player_gets_no_scene() -> void:
	await _start(GOZU)
	_player.stats.take_damage(99999.0)
	await wait_physics_frames(3)
	_beat()
	await wait_physics_frames(5)
	assert_false(_scene.is_playing())
	assert_true(Missions.is_processing())


func test_hands_come_back_as_they_were(held: Array = use_parameters([[&"axe"], [&"naginata"], [&"stew"], [&"sword", &"iron_shield"], [&"katana"], []])) -> void:
	await _start(GOZU)
	for id: StringName in held:
		Inventory.add(id, 1)
		_player.equip(id)
	await wait_physics_frames(5)
	var before := _hands()
	Input.action_press(&"attack")
	await wait_physics_frames(4)
	Input.action_release(&"attack")
	_beat()
	await _play_through()
	await wait_seconds(1.2)
	assert_eq(_hands(), before)
	assert_eq(_player.equipment.equipped_items().size(), held.size())


func _hands() -> Array:
	var seen: Array = []
	var gear := _player.equipment
	for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip]:
		for model in grip.get_children() if grip != null else []:
			if model is Node3D:
				seen.append([grip.name, model.is_visible_in_tree()])
	return seen


func test_what_he_carries_is_hidden_and_comes_back() -> void:
	await _start(GOZU)
	var cube: CarryItem = load("res://systems/items/smithing_cube.tscn").instantiate()
	_root.add_child(cube)
	cube.global_position = _player.global_position + Vector3(0.6, 0.3, 0)
	assert_true(_player.pick_up(cube))
	await wait_seconds(0.6)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	assert_false(cube.visible)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))
	assert_true(cube.visible)
	assert_eq(_player.held_item, cube)


func test_the_camera_never_stands_in_a_wall(corner: Vector3 = use_parameters([Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)])) -> void:
	await _start(GOZU, corner * 1.6 + Vector3.UP * 0.05)
	_add_box(Vector3(0, 3, -1.6), Vector3(30, 6, 0.6))
	_add_box(Vector3(2.6, 3, 0), Vector3(0.6, 6, 30))
	await wait_physics_frames(3)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	var inside := 0
	var frames := 0
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.exclude = _scene._ignored()
	while _scene.is_playing():
		await get_tree().process_frame
		query.transform.origin = _scene._camera.global_position
		inside += 0 if _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() else 1
		frames += 1
	assert_gt(frames, 30)
	assert_eq(inside, 0, "frames inside something")
