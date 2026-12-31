extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SleepingTree := preload("res://characters/enemies/cedar/cedar_tree.gd")
const SLOT := 3
const MIDDLE := Vector3(130, 13.93, 241.5)
const CEDAR := ^"Map/Forest/CedarSpirit"
const TREE := ^"Map/Forest/CedarTree"
const BEFORE: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests"]

var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Save._slot = 0
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func after_each() -> void:
	Input.action_release(&"ui_accept")
	await _leave()
	Save.delete_slot(SLOT)


func _leave() -> void:
	Missions._popups.clear()
	Fixtures.close_popup()
	get_tree().paused = false
	if _in_game():
		get_tree().unload_current_scene()
		await wait_process_frames(2)


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _write(done: Array[String], active: Array[String], at: Vector3, more := {}) -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var steps := {}
	for id in active:
		steps[id] = 1
	var systems := {"missions": {"active": active, "done": done, "steps": steps, "retrying": [], "tracked": ""}, "player": {"checkpoint": null, "equipped": [], "facing": [0, 0, 1], "health": 100.0, "stamina": 100.0, "position": [at.x, at.y, at.z]}}
	systems.merge(more)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify({"saved_at": 1797760295, "systems": systems, "version": 1}))
	file.close()


func _open() -> SleepingTree:
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60.0), "game scene opened")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.4)
	return get_tree().current_scene.get_node(TREE) as SleepingTree


func _cedar() -> CedarBoss:
	return get_tree().current_scene.get_node_or_null(CEDAR) as CedarBoss


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


## Beats him off the middle of his ring. The hero stands on his other side
func _beat() -> void:
	var cedar := _cedar()
	cedar._met = true
	cedar.barrier._intro_shown = true
	_player().global_position = cedar.ground_at(MIDDLE + Vector3(-6.0, 0.0, 4.0)) + Vector3.UP * 0.05
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 1.5)
	cedar.global_position = cedar.ground_at(MIDDLE + Vector3(-4.0, 0.0, 3.0)) + Vector3.UP * 0.05
	_player().global_position = cedar.ground_at(MIDDLE + Vector3(-6.0, 0.0, 4.0)) + Vector3.UP * 0.05
	await wait_physics_frames(5)
	cedar.hurtbox.ignores_hits = false
	cedar.stats.take_damage(99999.0)


func test_an_old_save_with_cedar_beaten_finds_him_as_a_tree() -> void:
	var done: Array[String] = BEFORE.duplicate()
	done.append_array(["sticky_situation", "broken_twig"])
	_write(done, [], MIDDLE + Vector3(0.1, 0.1, 0.2))
	var tree := await _open()
	assert_null(_cedar())
	assert_true(tree.standing)
	assert_almost_eq(tree.global_position, MIDDLE, Vector3.ONE * 0.05)
	var gap := (_player().global_position - tree.global_position) * Vector3(1, 0, 1)
	assert_between(gap.length(), 1.05, 1.7, "the hero saved in the middle stands beside him")
	assert_lt(absf(_player().global_position.y - tree.global_position.y), 1.0, "on the ground")


func test_a_save_before_the_fight_keeps_cedar_and_no_tree() -> void:
	_write(BEFORE, ["sticky_situation"], MIDDLE + Vector3(0, 0.6, -17.0))
	var tree := await _open()
	assert_not_null(_cedar())
	assert_false(tree.standing)
	assert_true(Save.save_game())
	await _leave()
	tree = await _open()
	assert_not_null(_cedar())
	assert_false(tree.visible)
	assert_eq(tree.collision_layer, 0)


func test_a_save_and_quit_in_his_ending_find_the_same_tree(moment: float = use_parameters([0.0, 1.0, 3.6, 6.0])) -> void:
	_write(BEFORE, ["sticky_situation"], MIDDLE + Vector3(0, 0.6, -17.0))
	var tree := await _open()
	await _beat()
	var fell := tree.spot()
	if moment > 0.0:
		var scene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
		assert_true(await Fixtures.wait_for(get_tree(), scene.is_playing, 4.0))
		await Fixtures.wait_for(get_tree(), func() -> bool: return false, moment)
	assert_true(Save.save_game())
	await _leave()
	for error in get_errors():
		if error.contains_text("Resumed function '_hold()'") or error.contains_text("Returning: Variant()"):
			error.handled = true
	tree = await _open()
	assert_null(_cedar(), "never both")
	assert_true(tree.standing)
	assert_almost_eq(tree.global_position, fell, Vector3.ONE * 0.05)
	assert_lt(Vector2(fell.x - MIDDLE.x + 4.0, fell.z - MIDDLE.z - 3.0).length(), 0.5, "where he fell")
	assert_eq(Inventory.count(&"boss_trophy"), 1)
	assert_gt(((_player().global_position - fell) * Vector3(1, 0, 1)).length(), 1.05)


func test_the_whole_ending_then_a_save_changes_nothing() -> void:
	var full := {"inventory": {"equipped": {}, "mission": {}, "slots": range(20).map(func(_i: int) -> Dictionary: return {"count": 1, "id": "torch"})}}
	_write(BEFORE, ["sticky_situation"], MIDDLE + Vector3(0, 0.6, -17.0), full)
	var tree := await _open()
	await _beat()
	var scene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	assert_true(await Fixtures.wait_for(get_tree(), scene.is_playing, 4.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not scene.is_playing(), 30.0))
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.3)
	assert_true(tree.standing)
	assert_null(_cedar())
	var world := get_tree().get_first_node_in_group(&"world_state")
	assert_eq(world._owed, ["boss_trophy"] as Array[String], "a full bag gets the Heartwood later")
	var at := tree.global_transform
	assert_true(Save.save_game())
	await _leave()
	tree = await _open()
	assert_almost_eq(tree.global_position, at.origin, Vector3.ONE * 0.02)
	assert_almost_eq(tree.global_basis.z, at.basis.z, Vector3.ONE * 0.02)
	Inventory.remove(&"torch", 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Inventory.count(&"boss_trophy") == 1, 2.0))


func test_a_grown_tree_is_the_same_after_two_loads(stage: int = use_parameters([2, 3])) -> void:
	var done: Array[String] = BEFORE.duplicate()
	done.append_array(["sticky_situation", "broken_twig", "the_truth"])
	if stage == 3:
		done.append("lantern_night")
	var spot := MIDDLE + Vector3(3.0, 0.0, 2.0)
	var saved := {"spot": [spot.x, spot.y, spot.z], "turn": 1.2, "size": stage, "told": stage, "waited": 0.4, "bloomed": stage == 3, "acorn": true}
	_write(done, [], spot + Vector3(2.4, 0.3, 0.0), {"cedar_tree": saved})
	for turn in 2:
		var tree := await _open()
		assert_true(tree.standing)
		assert_almost_eq(tree.global_position, spot, Vector3.ONE * 0.02)
		assert_almost_eq(tree.global_rotation.y, 1.2, 0.01)
		assert_eq(tree._blossom.visible, stage == 3)
		assert_eq(tree._petals.emitting, stage == 3, "petals fall from an open blossom only")
		assert_true(tree._sapling._model.scene_file_path == SleepingTree.Sapling.SIZES[stage - 1].resource_path, "the sapling keeps its size")
		assert_eq(tree._heaps.size(), 9)
		var now := tree.save_state()
		assert_eq([now["size"], now["told"], now["bloomed"], now["acorn"]], [stage, stage, stage == 3, true])
		assert_gt(float(now["waited"]), 0.39)
		assert_true(Save.save_game())
		await _leave()
