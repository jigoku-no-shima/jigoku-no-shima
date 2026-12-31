extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const Stage := preload("res://characters/enemies/boss/stage_player.gd")
const SLOT := 3
const BEFORE_CAVE: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "foul_water", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm"]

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


func _write(done: Array[String], active: Array[String], at: Vector3, pocket := {}, more := {}) -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var steps := {}
	for id in active:
		steps[id] = more.get("step", 0) if id == active[-1] else 0
	var systems := {
		"missions": {"active": active, "done": done, "steps": steps, "retrying": [], "tracked": ""},
		"inventory": {"slots": [], "mission": pocket},
		"player": {"checkpoint": null, "equipped": [], "facing": [0, 0, -1], "health": 100.0, "stamina": 100.0, "position": [at.x, at.y, at.z]},
	}
	if more.has("world"):
		systems["world"] = more["world"]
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


func _can_walk() -> bool:
	var player := _player()
	var from := player.global_position
	for turn in 4:
		Input.action_press([&"forward", &"left", &"back", &"right"][turn])
		await _pause(0.5)
		Input.action_release([&"forward", &"left", &"back", &"right"][turn])
		if ((player.global_position - from) * Vector3(1, 0, 1)).length() > 0.4:
			return true
	return false


func test_saved_and_left_in_the_middle_of_mezus_scene() -> void:
	var done: Array[String] = BEFORE_CAVE.duplicate()
	var active: Array[String] = ["the_seal"]
	_write(done, active, Vector3(330.0, 24.0, 310.0))
	await _open()
	var player := _player()
	for item: StringName in [&"sword", &"torch"]:
		Inventory.add(item, 1)
		player.equip(item)
	var worn := player.equipment.equipped_items().map(func(item: ItemData) -> StringName: return item.id)
	assert_eq(worn.size(), 2)
	var mezu: MezuBoss = get_tree().current_scene.get_node(^"Map/Pass/Mezu")
	mezu.barrier._intro_shown = true
	mezu.meet()
	mezu.global_position = mezu.ground_at(mezu.arena_center() + Vector3(6.0, 0.0, 6.0))
	player.global_position = mezu.ground_at(mezu.arena_center() + Vector3(8.0, 0.0, 3.0)) + Vector3.UP * 0.05
	mezu.begin_phase(2)
	mezu.stats.current_health = mezu.phase_three_health - 1.0
	mezu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		if Fixtures.popup_shown():
			Fixtures.close_popup()
		return mezu.in_scene, 15.0), "his scene")
	assert_false(player.visible)
	var spot := player.global_position
	assert_lt(mezu.horizontal_distance_to(spot), 7.5)
	assert_true(Save.save_game())
	await _leave()
	await _open()
	player = _player()
	assert_true(player.is_visible_in_tree())
	assert_lt(player.global_position.distance_to(spot), 1.0, "where he was put")
	assert_eq(player.equipment.equipped_items().map(func(item: ItemData) -> StringName: return item.id), worn)
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	await _pause(1.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing() and not cutscene.is_waiting(), 25.0), "his first scene again")
	assert_true(player.is_visible_in_tree())
	assert_true(await _can_walk(), "he can walk")
	assert_false(player.hurtbox.ignores_hits)
	assert_lte(player.hurtbox._spared_until, Engine.get_physics_frames() + 80)
	mezu = get_tree().current_scene.get_node(^"Map/Pass/Mezu")
	assert_eq(mezu.stats.current_health, mezu.stats.get_stat(StatNames.MAX_HEALTH), "his fight starts over")
