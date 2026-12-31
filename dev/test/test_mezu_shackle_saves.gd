extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SLOT := 3
const BEFORE_MEZU: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "foul_water", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm"]
const SHACKLE := &"mezu_shackle"
const MEZU := ^"Map/Pass/Mezu"

var _missions: Dictionary
var _inventory: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()


func after_all() -> void:
	Save._slot = 0
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)


func after_each() -> void:
	await _leave()
	Save.delete_slot(SLOT)


func _leave() -> void:
	Missions._popups.clear()
	Fixtures.close_popup()
	get_tree().paused = false
	if _in_game():
		get_tree().unload_current_scene()
		await wait_process_frames(2)
	for error in get_errors():
		if error.contains_text("Resumed function") or error.contains_text("\"t\" is null") or error.contains_text("Returning: Variant()"):
			error.handled = true


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _write(done: Array[String], active: Array[String], at: Vector3) -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var steps := {}
	for id in active:
		steps[id] = 0
	var systems := {
		"missions": {"active": active, "done": done, "steps": steps, "retrying": [], "tracked": ""},
		"inventory": {"slots": [], "mission": {}},
		"player": {"checkpoint": null, "equipped": [], "facing": [0, 0, -1], "health": 100.0, "stamina": 100.0, "position": [at.x, at.y, at.z]},
	}
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify({"saved_at": 1797760295, "systems": systems, "version": 1}))
	file.close()


func _open() -> void:
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60.0), "game scene opened")
	await _pause(0.6)


func _pause(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if Fixtures.popup_shown():
			Fixtures.close_popup()


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _held_and_owed() -> int:
	var world: Node = get_tree().get_first_node_in_group(&"world_state")
	return Inventory.count(SHACKLE) + (world.call(&"save_state")["owed"] as Array).count(String(SHACKLE))


func _fill_grid() -> void:
	var slots := []
	for i in Inventory.capacity():
		slots.append({"id": "torch", "count": 1})
	Inventory.load_state({"slots": slots})


func _beat_him() -> BossEnding:
	var mezu: MezuBoss = get_tree().current_scene.get_node(MEZU)
	mezu._met = true
	mezu.barrier._intro_shown = true
	_player().global_position = mezu.global_position - mezu.global_basis.z * 2.5 + Vector3.UP * 0.2
	await _pause(0.2)
	mezu.hurtbox.ignores_hits = false
	mezu.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return mezu.get_parent().has_node(^"BossEnding"), 3.0))
	return mezu.get_parent().get_node(^"BossEnding")


func _open_before_him() -> void:
	_write(BEFORE_MEZU, ["the_seal"], Vector3(346.4, 28.6, 296.3))
	await _open()


func test_a_save_before_the_fight_gives_nothing() -> void:
	await _open_before_him()
	assert_true(Save.save_game())
	await _beat_him()
	assert_eq(_held_and_owed(), 1)
	await _leave()
	await _open()
	assert_eq(_held_and_owed(), 0)
	assert_true(get_tree().current_scene.has_node(MEZU), "he stands again")


func test_a_save_in_his_last_scene_keeps_one_shackle(moment: Array = use_parameters([[0.2, false], [2.3, false], [4.0, true], [6.5, false], [2.3, true], [99.0, false], [99.0, true]])) -> void:
	await _open_before_him()
	if moment[1]:
		_fill_grid()
	var ending: BossEnding = await _beat_him()
	var end := Time.get_ticks_msec() + 14000
	while is_instance_valid(ending) and ending.time < moment[0] and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	assert_eq(is_instance_valid(ending), moment[0] < 90.0)
	assert_eq(_held_and_owed(), 1, "at %s" % [moment])
	assert_true(Save.save_game())
	await _leave()
	for again in 2:
		await _open()
		assert_eq(_held_and_owed(), 1, "loaded, %s" % [moment])
		assert_false(get_tree().current_scene.has_node(MEZU), "he stays gone")
		if moment[1] and again == 1:
			assert_eq(Inventory.count(SHACKLE), 0)
			Inventory.remove(&"torch", 1)
			await wait_process_frames(3)
			assert_eq(Inventory.count(SHACKLE), 1, "once there is room")
			assert_eq(_held_and_owed(), 1)
		assert_true(Save.save_game())
		await _leave()
