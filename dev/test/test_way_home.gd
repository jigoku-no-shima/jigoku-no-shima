extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const GAME := preload("res://game.tscn")
const MAP := preload("res://levels/map/map.tscn")
const BEFORE: Array[String] = ["where_am_i", "seek_the_elder"]
const WHO: Dictionary[StringName, Dictionary] = {
	&"kairi": {"at": "Map/Forest/Kairi", "quest": &"lost_kairi", "edge": ["Map/ChiefHouseArea/Box", 7.8]},
	&"joen": {"at": "Map/Pass/Camp/Joen", "quest": &"find_joen", "edge": ["Map/TetsuForgeArea/Box", 5.8]},
}

var _game: Node
var _player: Player


func before_each() -> void:
	Missions.load_state({"active": []})
	_game = GAME.instantiate()
	add_child(_game)
	_player = _game.get_node(^"Map/Player")


func after_each() -> void:
	Engine.time_scale = 1.0
	Dialogue.hide_dialogue()
	_game.free()
	get_tree().paused = false
	Missions.load_state({"active": []})


func _wait(frames: int) -> void:
	for i in frames:
		Missions._popups.clear()
		Dialogue.hide_dialogue()
		get_tree().paused = false
		await get_tree().physics_frame


func _friend(id: StringName) -> EscortNPC:
	return _game.get_node(NodePath(WHO[id]["at"] as String))


func _lead(id: StringName) -> EscortNPC:
	var quest: StringName = WHO[id]["quest"]
	Missions.load_state({"active": [String(quest)], "done": BEFORE})
	Missions._step[quest] = 1
	Missions.changed.emit()
	return _friend(id)


func _paths_ready() -> void:
	var paths := get_tree().get_first_node_in_group(&"people_paths") as NavigationRegion3D
	for i in 300:
		if NavigationServer3D.map_get_iteration_id(paths.get_navigation_map()) > 0 and not NavigationServer3D.map_get_path(paths.get_navigation_map(), Vector3(214, 5, 378), Vector3(232.4, 5.2, 358.5), true).is_empty():
			return
		await _wait(1)


func _is_home(friend: EscortNPC) -> bool:
	return friend.rescued and friend.horizontal_distance_to(friend.rescued_spot.global_position) < 0.6


func test_the_paths_fit_the_map() -> void:
	var map: Node3D = MAP.instantiate()
	for node in map.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and not script.is_tool():
			node.set_script(null)
	add_child_autofree(map)
	assert_false(map.get_node(^"PeoplePaths").is_stale(), "select PeoplePaths in map.tscn, press Rebuild Enemy Paths, save")


func test_the_whole_way_home_can_be_walked(id: StringName = use_parameters([&"kairi", &"joen"])) -> void:
	await _paths_ready()
	var friend := _friend(id)
	var way := friend._ask_way(friend.global_position, friend.rescued_spot.global_position)
	assert_lt(way[way.size() - 1].distance_to(friend.rescued_spot.global_position), 1.0)


func test_they_get_home_from_every_side_of_the_house(id: StringName = use_parameters([&"kairi", &"joen"])) -> void:
	await _paths_ready()
	var friend := _lead(id)
	var box := _game.get_node(NodePath(WHO[id]["edge"][0] as String)) as Node3D
	var half: float = WHO[id]["edge"][1]
	for side in 8:
		var way := Vector3(half, 0.0, half * (0.0 if side < 4 else 0.8)).rotated(Vector3.UP, side * PI / 2.0)
		var at := box.to_global(way)
		var hit := friend.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 8.0, at.z), Vector3(at.x, 0.0, at.z), 1))
		if hit.is_empty() or (hit["position"] as Vector3).y > 6.5:
			continue
		friend.place_at(hit["position"])
		friend.coming_home = true
		friend._set_rescued(friend.rescued_spot.global_position, 0.0)
		friend.state_machine.change_state(&"Return")
		Engine.time_scale = 3.0
		var arrived := false
		for i in 1500:
			await _wait(1)
			if _is_home(friend):
				arrived = true
				break
		Engine.time_scale = 1.0
		assert_true(arrived, "from %s, now %s" % [hit["position"], friend.global_position])
		friend.state_machine.change_state(&"Idle")


func test_a_save_with_somebody_stuck_heals(id: StringName = use_parameters([&"kairi", &"joen"])) -> void:
	var friend := _friend(id)
	var quest := String(WHO[id]["quest"])
	var spot := friend.rescued_spot.global_position
	for missions: Dictionary in [{"active": [], "done": BEFORE + [quest]}, {"active": [quest], "done": BEFORE, "steps": {quest: 2}}, {"active": ["the_boat"], "done": BEFORE + [quest, "jigoku_no_shima", "the_truth"]}]:
		for saved: Dictionary in [{}, {"rescued": false}, {"rescued": true, "home": [229.5, 5.5, 354.8], "yaw": 0.0}, {"rescued": true, "home": [spot.x, spot.y, spot.z], "yaw": 0.0}]:
			friend.rescued = false
			friend.place_at(Vector3(229.5, 5.5, 354.8))
			Missions.load_state(missions)
			friend.load_state(saved)
			await _wait(3)
			assert_true(_is_home(friend), "%s with %s" % [missions, saved])


func test_a_save_before_the_way_home_leaves_them_lost(id: StringName = use_parameters([&"kairi", &"joen"])) -> void:
	var friend := _friend(id)
	var quest := String(WHO[id]["quest"])
	for step in 2:
		Missions.load_state({"active": [quest], "done": BEFORE, "steps": {quest: step}})
		friend.load_state({})
		await _wait(3)
		assert_false(friend.rescued)
		assert_false(friend.is_escorting(), "asks again after a load")
		assert_almost_eq(friend.horizontal_distance_to(friend.lost_position), 0.0, 0.3)


func test_nothing_holds_them_for_good() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	_player.global_position = Vector3(214, 5.1, 372)
	friend.place_at(Vector3(214, 5.1, 366))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(14.0, 3.0, 0.2)
	wall.add_child(shape)
	_game.add_child(wall)
	wall.global_position = Vector3(214, 5.0, 368)
	for i in 600:
		await _wait(1)
		if friend.distance_to_player() < 3.0:
			break
	assert_lt(friend.distance_to_player(), 3.0, "climbed over it")


func test_left_far_behind_she_comes_back_without_being_seen_to_appear() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	_player.global_position = Vector3(214, 5.1, 366)
	friend.place_at(Vector3(133, 14.0, 256))
	var before := friend.global_position
	for i in 900:
		await _wait(1)
		if before.distance_to(friend.global_position) > 1.0:
			assert_false(friend.is_seen(before), "gone unseen")
			assert_false(friend.is_seen(friend.global_position), "there unseen")
		before = friend.global_position
		if friend.distance_to_player() < 3.0:
			break
	assert_lt(friend.distance_to_player(), 3.0)


func test_fainting_and_a_player_who_falls_send_her_back() -> void:
	var friend := _lead(&"kairi")
	for faints: bool in [true, false]:
		if not friend.is_escorting():
			Missions._step[&"lost_kairi"] = 1
			Missions.changed.emit()
		friend.place_at(Vector3(214, 5.1, 366))
		if faints:
			friend.stats.take_damage(9999.0)
		else:
			friend._on_player_died()
		await _wait(60)
		assert_false(friend.is_escorting())
		assert_almost_eq(friend.global_position.distance_to(friend.lost_position), 0.0, 0.5)
		assert_gt(friend.stats.current_health, 0.0)
		assert_eq(Missions.step_number(&"lost_kairi"), 0)


func test_no_way_ends_on_a_piece_cut_off_from_the_rest() -> void:
	await _paths_ready()
	var friend := _friend(&"joen")
	var spot := friend.rescued_spot.global_position
	for at: Vector3 in [Vector3(198, 4.8, 379.8), Vector3(200, 4.8, 379.8), Vector3(201, 4.8, 379.8), Vector3(202, 5.3, 379.8)]:
		var way := friend._ask_way(at, spot)
		assert_lt(way[way.size() - 1].distance_to(spot), 1.0, str(at))


func test_they_walk_round_a_player_who_stands_in_the_way() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	friend.place_at(Vector3(226.4, 5.0, 361.9))
	_player.global_position = Vector3(227.4, 5.1, 361.7)
	await _wait(2)
	for i in 900:
		await _wait(1)
		assert_false(friend.is_hopping(), "never climbs over him")
		if friend.is_hopping() or _is_home(friend):
			break
	assert_true(_is_home(friend))


func test_a_player_who_dies_in_the_village_did_not_bring_her_home() -> void:
	var friend := _lead(&"kairi")
	_player.global_position = Vector3(214, 5.1, 366)
	friend.place_at(Vector3(212, 5.1, 366))
	await _wait(5)
	_player.stats.take_damage(9999.0)
	assert_false(friend.is_escorting())
	assert_false(friend.rescued, "the quest failed")
	assert_eq(Missions.step_number(&"lost_kairi"), 0)
	assert_true(await Fixtures.wake_up(get_tree()))
	await _wait(5)
	assert_almost_eq(friend.global_position.distance_to(friend.lost_position), 0.0, 0.5)
	assert_true(friend.is_interactable(), "can be found again")


func test_the_whole_family_greets_and_goes_back_to_its_day() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	friend.place_at(Vector3(230.5, 5.2, 360.8))
	var greeted := {}
	for i in 900:
		await _wait(1)
		for relative in friend.family:
			if relative.gestures.playing == &"happy":
				greeted[relative.npc_id] = true
	assert_eq(greeted.size(), friend.family.size())
	for relative in friend.family:
		assert_ne(relative.state_machine.current_state.name, &"Welcome")


func test_somebody_left_behind_calls_and_never_races(id: StringName = use_parameters([&"kairi", &"joen"])) -> void:
	await _paths_ready()
	var friend := _lead(id)
	_player.global_position = Vector3(214, 5.1, 366)
	friend.place_at(Vector3(203, 5.0, 354))
	var fastest := 0.0
	Input.action_press(&"forward")
	for i in 240:
		_player.spring_arm_pivot.rotation.y = PI
		await _wait(1)
		if friend.stagger_left <= 0.0:
			fastest = maxf(fastest, Vector2(friend.velocity.x, friend.velocity.z).length())
	Input.action_release(&"forward")
	assert_gt(friend.calls_made, 0)
	assert_lt(friend.calls_made, 3, "does not nag")
	assert_gt(fastest, 1.0)
	assert_lt(fastest, friend.catch_up_speed + 0.2)
	for i in 1200:
		await _wait(1)
		if friend.distance_to_player() < 3.0 or friend.rescued:
			break
	assert_true(friend.distance_to_player() < 3.0 or friend.rescued, "comes after him once he waits, or is home, now %s" % friend.global_position)


func test_nobody_calls_at_a_player_beside_them() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	_player.global_position = Vector3(214, 5.1, 366)
	friend.place_at(Vector3(212, 5.1, 366))
	await _wait(300)
	assert_eq(friend.calls_made, 0)


func test_feet_splash_in_water_only_near_the_player() -> void:
	await _paths_ready()
	var friend := _lead(&"kairi")
	await _wait(5)
	var stream := _game.get_node(^"Map/Stream/WestTrickle") as Path3D
	var wet := stream.to_global(stream.curve.sample_baked(stream.curve.get_baked_length() * 0.5))
	var level: float = get_tree().get_first_node_in_group(&"fresh_water").level_at(wet)
	assert_gt(level, -100.0, "water at %s, shown %s" % [wet, stream.is_visible_in_tree()])
	wet.y = level - 0.15
	friend.place_at(wet)
	var wading := friend.get_node(^"Wading")
	_player.global_position = wet + Vector3(4.0, 1.0, 0.0)
	assert_true(wading.foot_down(wet))
	assert_false(wading.foot_down(wet + Vector3.UP * 0.5), "a bridge above it is dry")
	_player.global_position = wet + Vector3(60.0, 5.0, 0.0)
	assert_false(wading.foot_down(wet), "too far to see")


func test_every_villager_has_steps_for_water() -> void:
	for npc: NPC in get_tree().get_nodes_in_group(NPC.GROUP):
		assert_not_null(npc.get_node_or_null(^"Wading"), String(npc.name))


func test_a_hop_ends_when_she_is_placed_or_stops() -> void:
	var friend := _lead(&"kairi")
	await _paths_ready()
	for ends: Callable in [friend.place_at.bind(Vector3(214, 5.1, 366)), friend.fail_escort.bind("Lost"), friend.begin_talking]:
		if not friend.is_escorting():
			Missions._step[&"lost_kairi"] = 1
			Missions.changed.emit()
		friend.place_at(Vector3(214, 5.1, 370))
		await _wait(5)
		friend._start_hop(Vector3(1.0, 0.0, 0.0))
		assert_true(friend.is_hopping())
		ends.call()
		assert_false(friend.is_hopping(), str(ends))
		var at := friend.global_position
		assert_false(friend.update_hop(0.1))
		assert_eq(friend.global_position, at)


func test_no_hop_lands_on_the_player() -> void:
	var friend := _lead(&"kairi")
	friend.place_at(Vector3(214, 5.1, 370))
	_player.global_position = Vector3(215.2, 5.1, 370)
	await _wait(5)
	friend._way = PackedVector3Array([_player.global_position])
	friend._way_at = 0
	friend._start_hop((_player.global_position - friend.global_position) * Vector3(1.0, 0.0, 1.0))
	assert_true(friend.is_hopping())
	assert_lt(friend._hop_to.y, _player.global_position.y + 0.3)
	assert_gt(friend._hop_to.distance_to(_player.global_position), 0.6)
