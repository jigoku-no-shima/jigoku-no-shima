extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SLOT := 2
const SAVED_AT := Vector3(168.257461547852, 2.72848606109619, 462.430877685547)
const OLD_SAVE := '{"saved_at":1797760295,"systems":{"cedar_spirit":{"dormant_talks":0},"inventory":{"equipped":{},"mission":{"baby_doll":1},"slots":[{"count":1,"id":"torch"},{"count":1,"id":"akaname_tongue"},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{}]},"missions":{"active":["lost_kairi"],"done":["where_am_i","seek_the_elder"],"retrying":[],"steps":{"lost_kairi":0},"tracked":""},"money":{"balance":104},"player":{"checkpoint":null,"equipped":[],"facing":[-0.10538837313652,-0.108184918761253,0.0503983572125435],"health":100.0,"position":[168.257461547852,2.72848606109619,462.430877685547],"stamina":99.825},"shop":{"bought":{},"sold":{}},"world":{"beaten":[],"gone":[],"items":{"Map/Cave/SmithingCube":{"held":false,"position":[239.600006103516,52.0800018310547,213.800003051758],"rotation":[0.0,0.0,0.0]}},"npcs":{"Map/Cave/Camp/Genzo":{"heard_conversation":false,"received_item":false},"Map/Forest/Kairi":{"heard_conversation":false,"received_item":false,"rescued":false},"Map/Pass/Camp/Joen":{"heard_conversation":false,"received_item":false,"rescued":false},"Map/Pass/Camp/Mitsu":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Farmer":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Fisherman":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Hisako":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Kazuo":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Tetsu":{"heard_conversation":false,"received_item":false},"Map/Village/NPCs/Yohei":{"heard_conversation":false,"received_item":false}}}},"version":1}'

var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_dialogue()
	if _in_game():
		get_tree().unload_current_scene()
		await wait_process_frames(1)
	Save.delete_slot(SLOT)


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _write_save(text: String) -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_v1_0_save_loads_into_new_build() -> void:
	_write_save(OLD_SAVE)
	assert_true(Save.slot_exists(SLOT))
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game scene opened")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.2)
	var scene := get_tree().current_scene
	var player := get_tree().get_first_node_in_group(&"player") as Player
	assert_not_null(player)
	assert_gt(SAVED_AT.distance_to(player._spawn_position), 2.0, "saved spot differs from spawn")
	assert_lt(player.global_position.distance_to(SAVED_AT), 1.25, "at the saved spot")
	assert_gt(player.global_position.distance_to(player._spawn_position), 1.5, "not at spawn")
	assert_eq(Money.balance, 104)
	assert_eq(Inventory.count(&"torch"), 1)
	assert_eq(Inventory.count(&"akaname_tongue"), 1)
	assert_eq(Inventory.count(&"baby_doll"), 1)
	assert_true(Missions.is_done(&"where_am_i"))
	assert_true(Missions.is_done(&"seek_the_elder"))
	assert_true(&"lost_kairi" in Missions.active())
	assert_true(scene.has_node("Map/Forest/Kairi"), "Kairi still waiting")
	var hints := scene.get_node("Hints")
	assert_true(&"move" in hints._shown, "move hint known from progress")
	assert_true(&"menus" in hints._queue or hints._current == &"menus", "missions moved from M to J, so old players hear the keys")
	assert_ne(hints._current, &"move")
	var news := scene.find_child("MerchantNews", true, false)
	assert_not_null(news)
	assert_eq(news._unseen.size(), 0, "no merchant markers")
	var shop_notes := Missions._popups.filter(func(popup: Dictionary) -> bool: return String(popup["text"]).contains("shop") or String(popup["text"]).contains("wares"))
	assert_eq(shop_notes.size(), 0, "no shop popups")
	assert_false(Dialogue.active, "no popup on load")


func test_late_v1_0_saves_start_the_new_quests(stage: Array = use_parameters([
	[["the_seal"], [], ["shore_pests", "tetsus_charm"]],
	[[], ["Map/Pass/Mezu", "Map/Cave/Gozu", "Map/Summit/Enma"], ["shore_pests", "tetsus_charm", "caged_spirits", "lantern_night"]],
])) -> void:
	var story := ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "sticky_situation", "broken_twig", "splinter", "find_joen"]
	if stage[0].is_empty():
		story += ["the_seal", "warden", "the_summit", "jigoku_no_shima", "the_truth"]
	var data: Dictionary = JSON.parse_string(OLD_SAVE)
	data["systems"]["missions"] = {"active": stage[0], "done": story, "retrying": [], "steps": {}, "tracked": ""}
	data["systems"]["world"]["beaten"] = stage[1]
	_write_save(JSON.stringify(data))
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game scene opened")
	var titles: Array[String] = []
	var closed := func() -> bool:
		if Fixtures.popup_shown():
			titles.append(Missions._moment._heading.text if Missions._moment.visible else Dialogue._heading.text)
			Fixtures.close_popup()
		return not Dialogue.active and not Missions.has_popups()
	await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 3.0)
	assert_true(await Fixtures.wait_for(get_tree(), closed, 5.0), "popups closed")
	assert_eq(titles.size(), stage[2].size(), "one popup for each new quest")
	for id: String in stage[2]:
		assert_true(StringName(id) in Missions.active(), id)
	assert_false(get_tree().paused)
	var mezu := get_tree().current_scene.get_node_or_null("Map/Pass/Mezu") as ArenaBoss
	assert_eq(mezu != null, stage[1].is_empty())
	if mezu != null:
		assert_true(mezu.is_awake(), "the fight already under way goes on")


func test_a_saved_spot_under_new_land_is_lifted(spot: Vector3 = use_parameters([
	Vector3(96.0, 4.3, 370.0), Vector3(106.0, 3.8, 384.0), Vector3(126.0, 4.1, 376.0),
])) -> void:
	var player := await _open_at(spot)
	assert_lt(Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length(), 1.0, "same place")
	assert_gt(player.global_position.y, _land(player) - 0.1, "on top of the land")
	assert_true(player.is_on_floor())


func test_a_saved_spot_in_the_cave_stays() -> void:
	var spot := Vector3(371.0, 45.5, 155.0)
	var player := await _open_at(spot)
	assert_lt(player.global_position.distance_to(spot), 1.0)


func _open_at(spot: Vector3) -> Player:
	var data: Dictionary = JSON.parse_string(OLD_SAVE)
	data["systems"]["player"]["position"] = [spot.x, spot.y, spot.z]
	_write_save(JSON.stringify(data))
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 15.0), "game scene opened")
	await wait_physics_frames(90)
	return get_tree().get_first_node_in_group(&"player") as Player


func _land(player: Player) -> float:
	var terrain := get_tree().current_scene.get_node(^"Map/Terrain3D")
	return terrain.get(&"data").get_height(player.global_position)
