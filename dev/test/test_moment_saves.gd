extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SLOT := 3
const CUBE := ^"Map/Cave/SmithingCube"
const GATE := Vector3(313.0, 62.6, 101.5)
const BEFORE_CAVE: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "foul_water", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm", "the_seal", "warden"]
const BEFORE_SUMMIT: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "foul_water", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm", "the_seal", "warden", "caged_spirits"]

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


func _cubes() -> Array[Node]:
	return get_tree().get_nodes_in_group(CarryItem.GROUP).filter(func(item: CarryItem) -> bool: return item.item_id == &"smithing_cube" and not item.is_queued_for_deletion())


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


func test_a_save_while_he_lifts_the_cube_keeps_one_cube(moment: float = use_parameters([0.0, 0.3, 0.6, 0.9, 1.3, 2.2])) -> void:
	_write(BEFORE_CAVE, ["caged_spirits", "smithing_cube"], Vector3(243.5, 50.4, 208.5))
	await _open()
	var cube := get_tree().current_scene.get_node(CUBE) as CarryItem
	_player().global_position = cube.global_position + Vector3(0.9, 0.4, 0.0)
	await _pause(0.6)
	_player().fetch(cube)
	await _pause(moment)
	assert_true(Save.save_game())
	var held := _player().is_holding()
	await _leave()
	await _open()
	gut.p("saved at %.1f s, held %s, held after %s" % [moment, held, _player().is_holding()])
	var cubes := _cubes()
	assert_eq(cubes.size(), 1, "one cube")
	assert_eq(_player().is_holding(), held)
	if not held:
		var back := cubes[0] as CarryItem
		assert_false(back.is_held)
		assert_gt(back.global_position.y, 49.0, "not fallen out of the world")
		_player().global_position = back.global_position + Vector3(0.9, 0.4, 0.0)
		await _pause(0.6)
		_player().fetch(back)
		assert_true(await Fixtures.wait_for(get_tree(), _player().is_holding, 6.0), "he can lift it again")
		await _pause(1.2)
	assert_true(await _can_walk(), "free to walk")


func test_a_save_while_he_sets_the_seal_loses_nothing(moment: float = use_parameters([0.1, 1.0, 2.2, 3.6, 5.0, 6.5])) -> void:
	_write(BEFORE_SUMMIT, ["the_summit"], GATE, {"gate_seal": 1})
	await _open()
	var lock := get_tree().get_nodes_in_group(&"mission_spot").filter(func(spot: Node) -> bool: return spot.get(&"spot_id") == &"enma_gate")[0] as Node
	assert_true(lock.is_interactable())
	lock.start_dialogue(_player())
	await _pause(moment)
	assert_true(Save.save_game())
	var opened := Missions.step_number(&"the_summit") > 0
	await _leave()
	await _open()
	var seals := Inventory.count(&"gate_seal")
	gut.p("saved at %.1f s, opened %s, step after %d, seals %d" % [moment, opened, Missions.step_number(&"the_summit"), seals])
	assert_eq(Missions.step_number(&"the_summit") > 0, opened)
	lock = get_tree().get_nodes_in_group(&"mission_spot").filter(func(spot: Node) -> bool: return spot.get(&"spot_id") == &"enma_gate")[0] as Node
	assert_eq(lock.is_interactable(), not opened)
	assert_eq(_player().get_node(^"Armature/Skeleton3D/WornSeal").visible, seals > 0)
	if not opened:
		assert_eq(seals, 1, "the seal is still his")
		assert_true(await _can_walk(), "free to walk")
		lock.start_dialogue(_player())
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Missions.step_number(&"the_summit") > 0, 14.0), "it still opens")
		await _pause(6.0)
	assert_true(await _can_walk(), "free to walk")


func _joen() -> NPC:
	return get_tree().current_scene.get_node(^"Map/Pass/Camp/Joen") as NPC


func _give_from(angle: float) -> CarryItem:
	var home := {"rescued": true, "home": [201.156, 4.7, 375.107], "yaw": 0.0}
	_write(BEFORE_CAVE, ["caged_spirits", "smithing_cube"], Vector3(205.0, 5.6, 377.4), {}, {"step": 1, "world": {"npcs": {"Map/Pass/Camp/Joen": home}}})
	await _open()
	var joen := _joen()
	assert_lt(joen.global_position.distance_to(Vector3(201.156, 4.7, 375.107)), 1.0, "Joen is home")
	var cube := get_tree().current_scene.get_node(CUBE) as CarryItem
	_player().global_position = joen.global_position + Vector3(sin(angle), 0.15, cos(angle)) * 1.5
	_player().armature.rotation.y = _player().yaw_toward(joen.global_position)
	await _pause(0.5)
	assert_true(_player().pick_up(cube))
	await _pause(0.5)
	_player().hand_to(joen)
	return cube


func test_the_cube_before_joen_blocks_nobody(turn: int = use_parameters([0, 1, 2, 3, 4, 5, 6, 7])) -> void:
	var cube := await _give_from(TAU * turn / 8.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 8.0), "he thanks the hero")
	for n in 20:
		if Dialogue.active:
			Dialogue._choose(0)
		await _pause(0.3)
		if not Dialogue.active and not _player().is_talking:
			break
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Missions.is_done(&"smithing_cube"), 4.0), "mission done")
	assert_false(_player().is_holding())
	var lies := is_instance_valid(cube) and not cube.is_queued_for_deletion()
	gut.p("side %d: lies there %s, hero %s, cube %s, Joen %s" % [turn, lies, _player().global_position, cube.global_position if lies else Vector3.ZERO, _joen().global_position])
	assert_true(await _can_walk(), "free to walk")
	assert_true(_joen().is_interactable() if _joen().has_method(&"is_interactable") else true, "Joen can be talked to")
	assert_true(Save.save_game())
	if lies:
		assert_gt(((cube.global_position - _joen().global_position) * Vector3(1, 0, 1)).length(), 0.3, "not inside Joen")
		_player().global_position = Vector3(214, 5.6, 410)
		_player().settle_camera()
		await _pause(0.5)
		assert_false(is_instance_valid(cube), "gone once he is far")
	await _leave()
	await _open()
	assert_eq(_cubes().size(), 0, "not back after loading")
	assert_true(Missions.is_done(&"smithing_cube"))


func test_a_save_while_he_gives_the_cube_loses_nothing(moment: float = use_parameters([0.2, 0.7, 1.0, 1.5])) -> void:
	await _give_from(0.8)
	await _pause(moment)
	assert_true(Save.save_game())
	var done := Missions.is_done(&"smithing_cube")
	await _leave()
	await _open()
	gut.p("saved at %.1f s, done %s, cubes %d, held %s" % [moment, done, _cubes().size(), _player().is_holding()])
	assert_true(Missions.is_done(&"smithing_cube") or _cubes().size() == 1, "either given or still there")
	assert_true(await _can_walk(), "free to walk")
