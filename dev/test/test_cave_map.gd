extends GutTest

const GAME_SCENE := preload("res://game.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const OldSave := preload("res://dev/test/test_old_save.gd")
const PICTURE := preload("res://ui/travel/cave.png")
const SHARES := preload("res://ui/travel/cave_spots.png")
const SLOT := 2
const MOUTH := Vector3(386, 40.3, 241)
const OUTSIDE := Vector3(217, 13, 295)
const BEFORE_FIRE := Vector3(217.5, 59.1, 162.6)
const SPOTS: Array[Vector3] = [Vector3(386.3, 40.3, 243), Vector3(377, 41.1, 220), Vector3(362, 41, 221.8), Vector3(340, 42.4, 212), Vector3(337, 43.6, 195), Vector3(330, 45.5, 168.5), Vector3(362, 45.5, 182.4), Vector3(379, 45.5, 186), Vector3(367, 45.5, 155), Vector3(383, 45.5, 156), Vector3(321, 43.2, 204.6), Vector3(302, 43.9, 202), Vector3(270, 48.4, 203.8), Vector3(252, 49.8, 197), Vector3(241.5, 49.8, 211), Vector3(290, 53.5, 157), Vector3(272, 54.2, 156.2), Vector3(255, 55, 165), Vector3(235, 55, 165), Vector3(211, 59.2, 159.6), Vector3(206.4, 59.3, 152.6)]

var _game: Node
var _map: CanvasLayer
var _cave: Control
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
	await _use(_game)


func _use(game: Node) -> void:
	_map = game.get_node("IslandMap")
	_cave = _map._cave_painting
	_player = get_tree().get_first_node_in_group(&"player")
	assert_true(await wait_until(_player.is_on_floor, 5.0), "on the ground")
	_player.set_physics_process(false)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _in_saved_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _load_slot(systems: Dictionary, at := MOUTH) -> void:
	var data: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)
	data["systems"]["player"]["position"] = [at.x, at.y, at.z]
	data["systems"].merge(systems, true)
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_saved_game() and not Save.is_loading(), 60), "game scene opened")
	await _use(get_tree().current_scene)


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event)


func _close() -> void:
	_map.close()
	await get_tree().process_frame
	await get_tree().process_frame


func _known_count() -> int:
	return _cave._known.size()


func test_the_cave_has_its_own_map_and_outside_the_island_is_back() -> void:
	await _open_game()
	_player.global_position = MOUTH
	_press(KEY_M)
	assert_true(_cave.is_visible_in_tree())
	assert_false(_map._island.is_visible_in_tree())
	assert_eq(_map._name.text, "Cave")
	_press(KEY_ESCAPE)
	assert_false(_map.visible)
	await get_tree().process_frame
	await get_tree().process_frame
	_player.global_position = OUTSIDE
	_press(KEY_M)
	assert_true(_map._island.is_visible_in_tree())
	assert_false(_cave.is_visible_in_tree())


func test_the_whole_tunnel_counts_from_mouth_to_way_out() -> void:
	await _open_game()
	for spot: Vector3 in [Vector3(388, 40.3, 248), Vector3(205, 59.3, 146)]:
		_player.global_position = spot
		_map.open()
		assert_true(_cave.is_visible_in_tree(), str(spot))
		await _close()
	for spot: Vector3 in [Vector3(389.5, 40, 259), Vector3(205, 60, 138), Vector3(227, 59.3, 133.5), Vector3(300, 66, 180)]:
		_player.global_position = spot
		_map.open()
		assert_true(_map._island.is_visible_in_tree(), str(spot))
		await _close()


func test_only_the_stretch_the_player_stands_in_is_known() -> void:
	await _open_game()
	assert_eq(_known_count(), 0, "nothing from afar")
	_player.global_position = MOUTH
	_map.open()
	assert_eq(_cave._known, ["mouth"] as Array[String])
	assert_true(_cave.knows(MOUTH))
	assert_true(_cave.knows(Vector3(388, 40.3, 251)), "the whole stretch")
	assert_false(_cave.knows(Vector3(377, 41, 220)), "the first room is still ahead")


func test_every_real_spot_is_on_the_painted_floor() -> void:
	await _open_game()
	_player.set_physics_process(true)
	_player.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	var picture := PICTURE.get_image()
	for spot in SPOTS:
		_player.velocity = Vector3.ZERO
		_player.global_position = spot + Vector3.UP * 0.1
		assert_true(await wait_until(_player.is_on_floor, 2.0), "stands at %s" % spot)
		var at := _player.global_position
		assert_lt(Vector2(at.x - spot.x, at.z - spot.z).length(), 0.3, "nothing pushes the player away at %s" % spot)
		assert_eq(_map.area_at(at), &"cave")
		_cave.explore(at)
		assert_true(_cave.knows(at), "known at %s" % spot)
		var share: Vector2 = _cave.cave_point(at) / _cave.PAINTED
		var paint := picture.get_pixelv(Vector2i(share * Vector2(picture.get_size())))
		assert_gt(paint.a, 0.95, "painted at %s" % spot)


func test_every_stretch_has_a_spot_and_nothing_stays_dark() -> void:
	await _open_game()
	for spot in SPOTS:
		_cave.explore(spot)
	for spot: Vector3 in [Vector3(355, 41.5, 219.5), Vector3(336.5, 44, 192), Vector3(355, 45.4, 155), Vector3(307, 49, 160.4), Vector3(248.4, 51, 188), Vector3(322, 43, 205.5), Vector3(226, 56, 163.8)]:
		_cave.explore(spot)
	assert_eq(_known_count(), _cave.STRETCHES.size())
	_map.open()
	var sheets := SHARES.get_image()
	var part := sheets.get_size() / Vector2i(4, 2)
	for at: Vector2i in [Vector2i(150, 60), Vector2i(60, 55), Vector2i(200, 100), Vector2i(270, 170)]:
		var sum := 0.0
		for i in 8:
			var color := sheets.get_pixelv(at + part * Vector2i(i % 4, floori(i / 4.0)))
			sum += color.r + color.g + color.b
		assert_almost_eq(sum, 1.0, 0.03, "no gap between stretches at %s" % at)


func test_the_exit_fire_hides_what_is_behind_it() -> void:
	await _open_game()
	_player.global_position = BEFORE_FIRE
	_map.open()
	assert_true(_cave.knows(BEFORE_FIRE))
	assert_false(_cave.knows(Vector3(210, 59, 158.5)), "behind the fire")
	assert_false(_cave.exits.get_node("Summit").visible)
	await _close()
	_game.get_node("Map/Cave/ExitFire").free()
	_player.global_position = Vector3(211, 59.2, 159.6)
	_map.open()
	assert_true(_cave.knows(Vector3(210, 59, 158.5)), "with the fire gone")


func test_exits_show_once_they_are_found() -> void:
	await _open_game()
	_player.global_position = Vector3(340, 42.4, 212)
	_map.open()
	assert_false(_cave.exits.get_node("Mouth").visible)
	await _close()
	_player.global_position = Vector3(386.6, 40.3, 244)
	_map.open()
	assert_true(_cave.exits.get_node("Mouth").visible)
	assert_false(_cave.exits.get_node("Summit").visible)


func test_no_gate_shows_before_praying_on_either_map() -> void:
	await _open_game()
	var shrines := get_tree().get_nodes_in_group(&"shrine")
	assert_eq(shrines.size(), 5)
	_cave.explore_all()
	for shrine: Node3D in shrines:
		_player.global_position = shrine.global_position + shrine.global_basis.z * 1.5
		_map.open()
		assert_eq(_map._paper == _cave, shrine.shrine_id == &"cave")
		assert_eq(_map._paper.marks.get_child_count(), 0, "not prayed at %s" % shrine.shrine_id)
		await _close()
	_player.pray_at(&"cave", Vector3.ZERO)
	for place: Vector3 in [OUTSIDE, MOUTH]:
		_player.global_position = place
		_map.open()
		assert_eq(_map._paper == _cave, place == MOUTH)
		assert_eq(_map._paper.marks.get_child_count(), 1)
		await _close()


func test_the_diamond_shows_only_in_a_known_part() -> void:
	await _open_game()
	Missions.load_state({"active": ["warden"], "done": ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm", "the_seal"], "steps": {"warden": 0}, "tracked": "warden"})
	await wait_process_frames(3)
	Dialogue.hide_dialogue()
	assert_not_null(_map._waypoint.target(), "there is a target")
	_player.global_position = MOUTH
	await wait_process_frames(3)
	get_tree().paused = false
	_map.open()
	assert_true(_map.visible)
	assert_null(_map._target(), "Gozu's room is not known yet")
	await _close()
	_cave.explore(Vector3(300, 43.9, 200))
	_map.open()
	assert_eq(_map._target(), _map._waypoint.target())
	await _close()
	_player.global_position = OUTSIDE
	_map.open()
	assert_eq(_map._target(), _map._waypoint.target(), "the island map still shows it")


func test_new_parts_burn_in_once() -> void:
	await _open_game()
	_player.global_position = MOUTH
	_map.open()
	assert_true(_cave.has_news())
	await _close()
	assert_true(_cave.has_news(), "closed too soon, so it plays again")
	_map.open()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cave.paint.get_shader_parameter(&"burn") == 1.0, 4.0))
	assert_false(_cave.has_news())
	await _close()
	_map.open()
	assert_eq(_cave.paint.get_shader_parameter(&"burn"), 0.0)


func test_both_maps_burn_open() -> void:
	await _open_game()
	for place: Vector3 in [OUTSIDE, MOUTH]:
		_player.global_position = place
		_map.open()
		var paint: ShaderMaterial = _map._paper.paint
		assert_lt(paint.get_shader_parameter(&"open"), 0.2)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return paint.get_shader_parameter(&"open") == 1.0, 3.0))
		assert_eq(_map._marker.modulate.a, 1.0)
		await _close()


func test_save_round_trip_and_a_broken_text() -> void:
	await _open_game()
	_cave.explore(MOUTH)
	_cave.explore(Vector3(340, 42.4, 212))
	var before := _known_count()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_map.save_state()))
	assert_eq(saved["cave"], ["mouth", "shrine"])
	_cave.unpack("")
	assert_eq(_known_count(), 0)
	_map.load_state(saved)
	assert_eq(_known_count(), before)
	assert_false(_cave.has_news(), "known already, so no fire")
	_map.load_state({"visited": [], "burned": [], "cave": ""})
	assert_eq(_known_count(), 0)
	for broken: Variant in [[1, "nowhere", "mouth", "mouth"], 5, null]:
		_map.load_state({"visited": [], "burned": [], "cave": broken})
		assert_eq(_known_count(), 1 if broken is Array else 0, str(broken))


func test_an_old_save_in_the_cave_knows_only_the_place() -> void:
	await _load_slot({"island_map": {"visited": ["forest", "pass", "cave"], "burned": ["forest", "pass", "cave"]}}, OUTSIDE)
	assert_eq(_known_count(), 0)
	_player.global_position = MOUTH
	_map.open()
	assert_eq(_known_count(), 1)


func test_an_old_save_past_the_cave_knows_it_all() -> void:
	await _load_slot({"island_map": {"visited": ["forest", "pass", "cave", "summit_path"], "burned": ["forest"]}})
	await wait_process_frames(2)
	assert_true(_cave.knows(Vector3(384, 45.4, 156)))
	assert_true(_cave.knows(Vector3(205, 59.2, 146)))
	assert_false(_cave.has_news())


func test_a_v1_0_save_past_the_cave_knows_it_all() -> void:
	var player: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)["systems"]["player"]
	player["shrines"] = ["village", "summit_path"]
	await _load_slot({"player": player})
	await wait_process_frames(2)
	assert_true(_cave.knows(Vector3(240, 49.7, 212)))


func test_a_new_save_past_the_cave_keeps_the_gaps() -> void:
	await _open_game()
	_cave.explore(MOUTH)
	var saved: Dictionary = _map.save_state()
	saved["visited"] = ["forest", "pass", "cave", "summit_path"]
	_map.load_state(saved)
	await wait_process_frames(2)
	assert_false(_cave.knows(Vector3(384, 45.4, 156)), "never went there")


func test_a_save_with_cells_keeps_what_it_had_uncovered() -> void:
	await _open_game()
	var bits := PackedByteArray()
	bits.resize(ceili(205 * 127 / 8.0))
	for spot: Vector3 in [MOUTH, Vector3(300, 43.8, 200), Vector3(248.4, 51, 188)]:
		var i := int(spot.z - 135.0) * 205 + int(spot.x - 195.0)
		bits[i >> 3] |= 1 << (i & 7)
	_map.load_state({"visited": ["cave"], "burned": ["cave"], "cave": Marshalls.raw_to_base64(bits.compress(FileAccess.COMPRESSION_DEFLATE))})
	for stretch: String in ["mouth", "gozu", "hub_steps"]:
		assert_has(_cave._known, stretch)
	assert_eq(_known_count(), 3)
	assert_false(_cave.has_news(), "known already, so no fire")
	assert_eq(_map.save_state()["cave"].size(), 3, "saved the new way")
