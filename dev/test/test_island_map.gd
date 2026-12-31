extends GutTest

const GAME_SCENE := preload("res://game.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const OldSave := preload("res://dev/test/test_old_save.gd")
const Island := preload("res://ui/travel/island_painting.gd")
const OPENING := preload("res://ui/opening/opening.tscn")
const SLOT := 2
const ROUTE: Array[StringName] = [&"forest", &"pass", &"cave", &"summit_path", &"summit"]
const SPOTS := {
	Vector3(168, 1.6, 465): &"shore",
	Vector3(207, 5.7, 414): &"village",
	Vector3(217.5, 4.6, 358.8): &"village",
	Vector3(291.25, 5.25, 364): &"village",
	Vector3(136.6, 12.93, 312): &"forest",
	Vector3(197, 12.4, 295): &"forest",
	Vector3(213, 13, 295): &"pass",
	Vector3(310, 22.19, 325.5): &"pass",
	Vector3(388, 41, 252): &"pass",
	Vector3(386, 41.6, 241): &"cave",
	Vector3(346.5, 42.3, 217): &"cave",
	Vector3(300, 43.8, 200): &"cave",
	Vector3(207, 59.2, 146): &"summit_path",
	Vector3(231.5, 59.02, 135.3): &"summit_path",
	Vector3(313, 61.8, 100): &"summit_path",
	Vector3(313, 62.3, 78): &"summit",
	Vector3(443, 2, 385): &"shore",
	Vector3(57, 14, 467): &"shore",
}

var _game: Node
var _map: CanvasLayer
var _player: Player
var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})


func after_each() -> void:
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	Save.play_opening = false
	if is_instance_valid(_game):
		_game.free()
	if _in_saved_game():
		get_tree().unload_current_scene()
		await wait_process_frames(1)
	get_tree().paused = false
	Save.delete_slot(SLOT)
	Save._slot = 0


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func _open_game() -> void:
	_game = GAME_SCENE.instantiate()
	add_child(_game)
	_use(_game)
	await wait_physics_frames(3)


func _use(game: Node) -> void:
	_map = game.get_node("IslandMap")
	_player = get_tree().get_first_node_in_group(&"player")
	_player.set_physics_process(false)


func _in_saved_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _load_slot(systems: Dictionary) -> void:
	var data: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)
	data["systems"].merge(systems, true)
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_saved_game() and not Save.is_loading(), 60), "game scene opened")
	_use(get_tree().current_scene)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	get_viewport().push_input(event)


func _stays_shut(why: String) -> void:
	_key(KEY_M)
	assert_false(_map.visible, "%s: M" % why)
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert_false(_map.visible, "%s: D-pad down" % why)


func _shrine(id: StringName) -> Node3D:
	for shrine in get_tree().get_nodes_in_group(&"shrine"):
		if shrine.shrine_id == id:
			return shrine
	return null


func test_keyboard_and_pad_open_and_close_it() -> void:
	await _open_game()
	for pair: Array in [[_key, KEY_M, _key, KEY_M], [_key, KEY_M, _key, KEY_ESCAPE], [_pad, JOY_BUTTON_DPAD_DOWN, _pad, JOY_BUTTON_DPAD_DOWN], [_pad, JOY_BUTTON_DPAD_DOWN, _pad, JOY_BUTTON_B]]:
		pair[0].call(pair[1])
		assert_true(_map.visible, "opens")
		assert_true(get_tree().paused)
		assert_null(get_viewport().gui_get_focus_owner(), "nothing takes focus")
		pair[2].call(pair[3])
		assert_false(_map.visible, "closes")
		await get_tree().process_frame
		await get_tree().process_frame
		assert_false(get_tree().paused)
		assert_false(_game.get_node("PauseMenu").visible, "Escape closes only the map")


func test_every_area_is_found() -> void:
	await _open_game()
	for spot: Vector3 in SPOTS:
		assert_eq(_map.area_at(spot), SPOTS[spot], str(spot))
	for id: StringName in [&"village", &"forest", &"pass", &"cave", &"summit_path"]:
		assert_eq(_map.area_at(_shrine(id).global_position), id, "shrine")


func test_the_marker_sits_where_the_travel_map_puts_it() -> void:
	await _open_game()
	var painting: Control = _map._island.get_node("Painting")
	for spot: Vector3 in SPOTS:
		var on_travel := Island.map_point(spot) / Island.PAINTED
		assert_almost_eq(_map._island.spot(spot) / painting.size, on_travel, Vector2(0.001, 0.001))
		assert_true(Rect2(0, 0, 1, 1).has_point(on_travel), "on the painting")


func test_the_words_name_the_place_and_the_tracked_step() -> void:
	await _open_game()
	_map.open()
	assert_eq(_map._name.text, "Shore")
	assert_false(_map._step.visible, "nothing tracked")
	_map.close()
	await get_tree().process_frame
	Missions.load_state({"active": ["the_seal"], "steps": {"the_seal": 0}})
	_player.global_position = Vector3(300, 43.8, 200)
	get_tree().paused = false
	_map.open()
	assert_eq(_map._name.text, "Cave")
	assert_true(_map._step.visible)
	assert_eq(_map._step.text, Missions.step_text(&"the_seal", 0))


func test_the_bathhouse_and_the_rice_fields_have_names_but_no_cloud() -> void:
	await _open_game()
	var bathhouse: Node3D = _game.get_node("Map/Bathhouse/Hall/Floor")
	var paddies: Array[Node] = _game.get_node("Map/RiceFields/Paddies").find_children("Paddy*", "Node3D", false)
	assert_eq(paddies.size(), 10)
	var named := {bathhouse.global_position: "Old Bathhouse", _game.get_node("Map/Bathhouse/ChangingRoom").global_position: "Old Bathhouse"}
	for paddy: Node3D in paddies:
		named[(paddy.get_node("Water") as Node3D).global_position] = "Rice Fields"
	named[Vector3(168, 1.6, 465)] = "Shore"
	named[Vector3(291.25, 5.25, 364)] = "Village"
	named[Vector3(443, 2, 385)] = "Shore"
	for at: Vector3 in named:
		_player.global_position = at
		_map._area = _map.area_at(at)
		assert_eq(_map._place_name(), named[at], str(at))
		assert_false(_map._area in _map.CLOUDS, "opens no cloud from " + str(at))


func test_the_diamond_of_a_place_to_go_to_sits_on_that_place() -> void:
	await _open_game()
	Missions.load_state({"active": ["foul_water"], "steps": {"foul_water": 0}, "tracked": "foul_water"})
	await wait_process_frames(3)
	var bathhouse: Node3D = _game.get_node("Map/Bathhouse/Hall/Floor")
	assert_almost_eq(Island.map_point(_map._target().global_position), Island.map_point(bathhouse.global_position), Vector2(3, 3))
	var forge: Node3D = _game.get_node("Map/TetsuForgeArea/Box")
	_game.get_node("Waypoint")._target = _game.get_node("Map/TetsuForgeArea")
	assert_eq(_map._target().global_position, forge.global_position)


func test_it_stays_shut_over_every_other_screen() -> void:
	await _open_game()
	var down := func() -> void: _pad(JOY_BUTTON_DPAD_DOWN)
	Dialogue.show_dialogue("Well?", ["Yes", "No"] as Array[String])
	_stays_shut("dialogue")
	assert_eq(Dialogue._selected, 1, "D-pad down still picks the next answer")
	Dialogue.hide_dialogue()
	for screen_name: String in ["InventoryScreen", "MissionScreen", "PauseMenu"]:
		var screen := _game.get_node(screen_name)
		screen.open()
		assert_true(screen.visible, screen_name)
		_stays_shut(screen_name)
		screen.close()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_false(get_tree().paused, screen_name)
	var pause := _game.get_node("PauseMenu")
	pause.open()
	await get_tree().process_frame
	await get_tree().process_frame
	down.call()
	var first := get_viewport().gui_get_focus_owner()
	assert_not_null(first, "D-pad down reaches the pause menu")
	down.call()
	assert_ne(get_viewport().gui_get_focus_owner(), first, "and moves down it")
	pause.close()
	var shop := _game.get_node("Shop")
	shop.open(load("res://shop/stocks/island_merchants.tres"), "Shop")
	assert_true(shop.visible)
	_stays_shut("shop")
	shop.close()
	await get_tree().process_frame
	await get_tree().process_frame
	for id: StringName in [&"village", &"forest"]:
		_player.pray_at(id, _shrine(id).respawn_spot())
	_shrine(&"village").start_travel(_player)
	assert_true(get_tree().paused)
	_stays_shut("travel")


func test_it_stays_shut_during_scenes() -> void:
	await _open_game()
	var cutscene: Cutscene = _game.get_node("Cutscene")
	cutscene.play(_player.camera.global_transform, func() -> float: return 0.0)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	_stays_shut("cutscene")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 10.0))
	var ending := _game.get_node("Ending")
	ending.start_lanterns(_player)
	_stays_shut("the fade to the lanterns")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending._playing, 5.0))
	_stays_shut("the lanterns")
	ending._playing = false
	await ending._leave_stage()
	assert_false(get_tree().paused)
	Save.play_opening = true
	var opening := OPENING.instantiate()
	_game.add_child(opening)
	assert_true(get_tree().paused)
	_stays_shut("opening")
	opening.free()
	get_tree().paused = false


func test_it_stays_shut_while_dead() -> void:
	await _open_game()
	_player.set_physics_process(true)
	_player.stats.take_damage(9999.0)
	_stays_shut("the moment of death")
	var screen := _game.get_node("DeathScreen")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return screen._waiting, 8.0))
	_stays_shut("wake up")
	assert_true(await Fixtures.wake_up(get_tree()))


func test_standing_in_an_area_opens_it_and_new_game_knows_none() -> void:
	await _open_game()
	assert_eq(_map._visited, [] as Array[StringName])
	_player.global_position = Vector3(136.6, 12.93, 312)
	assert_true(await wait_until(func() -> bool: return &"forest" in _map._visited, 2.0))
	assert_eq(_map._burned, [] as Array[StringName], "burns at the next look")
	assert_eq(_map._visited, [&"forest"] as Array[StringName])


func test_the_cloud_burns_once_and_a_quick_look_does_not_lose_it() -> void:
	await _open_game()
	_player.global_position = Vector3(136.6, 12.93, 312)
	_map.open()
	var paint: ShaderMaterial = _map._island.paint
	assert_eq(paint.get_shader_parameter(&"cloud_count"), 5)
	_map.close()
	assert_eq(_map._burned, [] as Array[StringName], "too quick to see")
	await get_tree().process_frame
	await get_tree().process_frame
	_map.open()
	assert_eq(paint.get_shader_parameter(&"cloud_count"), 5, "plays again")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return paint.get_shader_parameter(&"burns")[0] == 1.0, 4.0))
	assert_eq(paint.get_shader_parameter(&"burns")[1], 0.0, "only the new area")
	assert_eq(_map._burned, [&"forest"] as Array[StringName])
	_map.close()
	await get_tree().process_frame
	await get_tree().process_frame
	_map.open()
	assert_eq(paint.get_shader_parameter(&"cloud_count"), 4, "gone for good")
	assert_eq(paint.get_shader_parameter(&"burns")[0], 0.0)


func test_only_prayed_shrines_have_a_gate() -> void:
	await _open_game()
	_map.open()
	assert_eq(_map._island.marks.get_child_count(), 0)
	_map.close()
	await get_tree().process_frame
	await get_tree().process_frame
	_player.pray_at(&"forest", Vector3.ZERO)
	_map.open()
	assert_eq(_map._island.marks.get_child_count(), 1)
	var mark: Button = _map._island.marks.get_child(0)
	assert_eq(mark.text, "Forest")
	assert_true(mark.disabled, "no travel from here")
	assert_eq(mark.focus_mode, Control.FOCUS_NONE)


func test_save_round_trip() -> void:
	await _open_game()
	_map._visited.assign([&"forest", &"pass"])
	_map._burned.assign([&"forest"])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_map.save_state()))
	_map._visited.clear()
	_map._burned.clear()
	_map.load_state(saved)
	await wait_process_frames(2)
	assert_eq(_map._visited, [&"forest", &"pass"] as Array[StringName])
	assert_eq(_map._burned, [&"forest"] as Array[StringName], "the pass still burns")


func test_v1_0_save_on_the_shore_knows_nothing_more() -> void:
	await _load_slot({})
	assert_eq(_map._visited, [] as Array[StringName])


func test_v1_0_save_counts_the_last_shrine_and_the_place() -> void:
	var player: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)["systems"]["player"]
	var spot := Vector3(310, 23, 325.5)
	player["checkpoint"] = [spot.x, spot.y, spot.z]
	await _load_slot({"player": player})
	assert_eq(_map._visited, ROUTE.slice(0, 2), "checkpoint in the pass, and the forest on the way")
	assert_eq(_map._burned, _map._visited, "known already, so no fire")


func test_a_save_before_the_map_counts_every_shrine() -> void:
	var player: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)["systems"]["player"]
	player["shrines"] = ["village", "summit_path"]
	await _load_slot({"player": player})
	assert_eq(_map._visited, ROUTE.slice(0, 4))


func test_a_loaded_map_keeps_what_it_knew() -> void:
	await _load_slot({"island_map": {"visited": ["forest", "pass"], "burned": ["forest"]}})
	assert_eq(_map._visited, ROUTE.slice(0, 2))
	assert_eq(_map._burned, ROUTE.slice(0, 1))


func test_v1_0_save_counts_finished_missions() -> void:
	var missions := {"active": ["the_summit"], "done": ["where_am_i", "seek_the_elder", "lost_kairi", "the_seal", "warden"], "retrying": [], "steps": {"the_summit": 0}, "tracked": ""}
	await _load_slot({"missions": missions})
	assert_eq(_map._visited, ROUTE.slice(0, 3), "Gozu is beaten, so the cave and the way there are known")


func test_a_jump_on_the_islets_does_not_count_as_the_pass() -> void:
	await _open_game()
	_player.set_physics_process(true)
	_player.global_position = Vector3(428, 11, 332)
	assert_true(await wait_until(_player.is_on_floor, 3.0), "lands on the islet")
	_player.velocity.y = 6.0
	_player.global_position.y += 1.5
	await wait_physics_frames(2)
	assert_false(_player.is_on_floor(), "in the air")
	assert_eq(_map.area_at(_player.global_position), &"pass", "too high for the shore from here")
	_map.open()
	assert_eq(_map._visited, [] as Array[StringName])
	assert_eq(_map._area, &"shore")
