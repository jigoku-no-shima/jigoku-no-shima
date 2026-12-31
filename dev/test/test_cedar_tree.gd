extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const TREE := preload("res://characters/enemies/cedar/cedar_tree.tscn")
const SAPLING := preload("res://assets/forest/sapling.tscn")
const SleepingTree := preload("res://characters/enemies/cedar/cedar_tree.gd")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const FAR := Vector3(70, 0.05, 0)

class Clock extends Node:
	var now := 0.4
	func age() -> float:
		return now


var _player: Player
var _tree: SleepingTree
var _clock: Clock
var _forest: Node3D
var _scene: Cutscene
var _bag: Dictionary


func before_each() -> void:
	super()
	_bag = Inventory.save_state()
	Inventory.load_state({})
	Missions.load_state({"active": []})
	_clock = Clock.new()
	_clock.name = "DayNight"
	_root.add_child(_clock)
	_forest = Node3D.new()
	_root.add_child(_forest)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 3)
	_root.add_child(_player)


func after_each() -> void:
	get_tree().paused = false
	Missions.set_process(true)
	Inventory.load_state(_bag)
	Input.action_release(&"ui_accept")


func _story(done: Array[String]) -> void:
	Missions.load_state({"active": [], "done": done})


## The forest as a loaded game has it: everybody ready, then the save, then what they put off
func _plant(saved := {}) -> void:
	var sapling := SAPLING.instantiate() as Node3D
	sapling.name = "Sapling"
	sapling.position = Vector3(2.7, 0, -0.7)
	_forest.add_child(sapling)
	_tree = TREE.instantiate()
	_forest.add_child(_tree)
	_tree.load_state(saved)
	await wait_physics_frames(3)


func _resaved() -> Dictionary:
	return JSON.parse_string(JSON.stringify(_tree.save_state()))


func _replant() -> void:
	var saved := _resaved()
	for old in _forest.get_children():
		old.free()
	await _plant(saved)


func _height() -> float:
	var top := 0.0
	for mesh: MeshInstance3D in _tree._sapling._model.find_children("*", "MeshInstance3D"):
		top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
	return top


func _touch_through(seconds := 8.0) -> void:
	_tree.touch(_player)
	assert_true(_tree.is_busy())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _tree.is_busy(), seconds), "it ends")


func test_nothing_stands_there_before_he_is_beaten() -> void:
	await _plant()
	assert_false(_tree.standing)
	assert_false(_tree.visible)
	assert_eq(_tree.collision_layer, 0)
	assert_eq(_tree._bark.collision_layer, 0)


func test_an_old_save_finds_him_in_the_middle_of_his_ring() -> void:
	_story(["sticky_situation"])
	await _plant()
	assert_true(_tree.visible)
	assert_eq(_tree.collision_layer, 1)
	assert_almost_eq(_tree.global_position, Vector3.ZERO, Vector3.ONE * 0.01)
	assert_true(_tree._look._heart.visible, "his heart beats on")
	assert_eq(_height() < 0.45, true, "the sapling is small")


func test_he_stays_where_he_fell(at: Vector3 = use_parameters([Vector3(4, 0, 5), Vector3(-9.8, 0, 0), Vector3(2.7, 0, -0.7), Vector3(0, 0, 3)])) -> void:
	_scene = CUTSCENE.instantiate()
	_root.add_child(_scene)
	await _plant()
	var cedar := CEDAR.instantiate() as CedarBoss
	cedar.position = at
	_forest.add_child(cedar)
	await wait_physics_frames(20)
	Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": 1}})
	cedar.stats.take_damage(99999.0)
	var saved := _resaved()
	var early := Vector3(saved["spot"][0], saved["spot"][1], saved["spot"][2])
	assert_eq(Inventory.count(&"boss_trophy"), 1, "the Heartwood is his at once")
	assert_true(Missions.is_done(&"sticky_situation"))
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 4.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _tree.standing, 30.0), "the tree takes over")
	await wait_physics_frames(3)
	assert_false(is_instance_valid(cedar), "one Cedar only")
	assert_almost_eq(_tree.global_position, early, Vector3.ONE * 0.02, "a save from the first moment knows the place")
	assert_lt(_tree.global_position.length(), 8.6, "inside his ring")
	assert_gt((_tree.global_position - _tree._sapling.global_position).length(), 2.0, "off his sapling")
	assert_lt(Vector2(_tree.global_position.x - at.x, _tree.global_position.z - at.z).length(), 2.2, "near where he fell")
	assert_gt((_tree.global_position - _player.global_position).length(), 1.05, "the hero is not in the trunk")
	var spot := _tree.global_position
	await _replant()
	assert_almost_eq(_tree.global_position, spot, Vector3.ONE * 0.02, "after loading too")
	assert_true(_tree.standing)


func test_he_becomes_the_tree_without_his_scene_too() -> void:
	await _plant()
	var cedar := CEDAR.instantiate() as CedarBoss
	cedar.position = Vector3(3, 0, 4)
	_forest.add_child(cedar)
	await wait_physics_frames(10)
	Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": 1}})
	cedar.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _tree.standing, 6.0))
	assert_almost_eq(_tree.global_position.x, 3.0, 0.1)


func test_a_save_from_inside_the_trunk_puts_the_hero_beside_it() -> void:
	_story(["sticky_situation"])
	_player.global_position = Vector3(3.1, 0.05, 4.0)
	await _plant({"spot": [3.0, 0.0, 4.0], "turn": 1.0})
	assert_gt((_player.global_position - Vector3(3, 0.05, 4)).length(), 1.05)
	assert_lt((_player.global_position - Vector3(3, 0.05, 4)).length(), 1.6)
	await wait_physics_frames(20)
	assert_true(_player.is_on_floor())


func test_the_hero_stands_still_for_a_touch_and_is_free_after() -> void:
	_story(["sticky_situation"])
	await _plant()
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	assert_true(await wait_until(func() -> bool: return Dialogue.prompt_panel.visible, 1.0))
	assert_true(Dialogue.prompt_label.text.contains("touch the bark"))
	Missions._popups.clear()
	Fixtures.close_popup()
	_tree._bark.start_dialogue(_player)
	assert_true(_player.is_talking)
	assert_false(_player.camera.current, "both of them in one picture")
	assert_false(Dialogue.prompt_panel.visible)
	assert_false(get_tree().paused)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _tree._words.visible, 3.0), "a line at the top")
	assert_eq(_tree._line.text, SleepingTree.LINES[0][0])
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _tree.is_busy(), 6.0))
	assert_false(_player.is_talking)
	assert_false(_tree._bark.is_interactable(), "not while the picture glides back")
	assert_false(Dialogue.prompt_panel.visible)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.camera.current, 2.0), "his own view again")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.prompt_panel.visible, 1.0), "and again")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _tree._words.visible, 6.0), "and it goes")


func test_he_can_be_touched_from_behind() -> void:
	_story(["sticky_situation"])
	await _plant()
	for i in 8:
		_player.global_position = _tree.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 1.5 + Vector3.UP * 0.05
		await wait_physics_frames(5)
		assert_true(_player.get_node(^"InteractionArea").call(&"_closest_interactable") == _tree._bark, "from side %d" % i)


func test_a_second_touch_leaves_the_first_light_running() -> void:
	_story(["sticky_situation"])
	await _plant()
	var light := _tree._root_light
	light.shine()
	await wait_seconds(1.5)
	light.shine()
	await wait_seconds(1.0)
	assert_gt(light._waves[0].x, light._waves[1].x, "the first one is ahead")
	assert_gt(light._waves[0].y, 0.9, "and still bright")
	assert_gt(light._waves[1].y, 0.9)
	await wait_seconds(light.STARTS + light.RUNS + light.FADES)
	assert_false(light.visible, "dark again after the last one")


func test_a_hit_ends_the_touch_at_once() -> void:
	_story(["sticky_situation"])
	await _plant()
	Inventory.add(&"tree_sap", 1)
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	_tree.touch(_player)
	await wait_seconds(0.4)
	_player.hurtbox.take_hit(10.0, Vector3(0, 0, 4))
	assert_false(_tree.is_busy())
	assert_false(_player.is_talking)
	await wait_seconds(2.5)
	assert_true(_player.camera.current)
	assert_eq(_forest.find_children("*", "RigidBody3D", true, false).size(), 0, "no acorn after that")
	assert_false(_tree._acorn_seen)


func test_sap_in_the_bag_drops_an_acorn_and_stays_there() -> void:
	_story(["sticky_situation"])
	await _plant()
	Inventory.add(&"tree_sap", 1)
	var health := _player.stats.current_health
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	Missions._popups.clear()
	Fixtures.close_popup()
	_tree.touch(_player)
	assert_false(Dialogue.prompt_panel.visible)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _tree._acorn_seen, 8.0), "the first time always")
	assert_false(Dialogue.prompt_panel.visible, "not before the acorn falls")
	assert_true(_player.is_talking)
	var acorn := _forest.find_children("*", "RigidBody3D", true, false)[0] as RigidBody3D
	var crown := _tree._crown(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not acorn.freeze, 3.0), "it lands on him")
	assert_lt(acorn.global_position.distance_to(_tree._head(_player) * crown), 0.12, "on the top of his head")
	assert_gt(acorn.linear_velocity.y, 1.0, "and bounces off")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _tree.is_busy(), 7.0))
	assert_false(_player.is_talking)
	assert_eq(Inventory.count(&"tree_sap"), 1)
	assert_eq(_player.stats.current_health, health)
	assert_eq(_tree._line.text, SleepingTree.ACORN_LINE)
	var lies := acorn.global_position
	assert_between(lies.y, 0.02, 0.2, "on the ground")
	assert_lt(lies.distance_to(_player.global_position), 1.6, "close to him")
	await wait_seconds(1.0)
	assert_lt(acorn.global_position.distance_to(lies), 0.01, "and stays there")
	await _replant()
	assert_true(_tree._acorn_seen)


func test_the_sapling_waits_for_the_story_a_day_and_an_empty_forest() -> void:
	_story(["sticky_situation"])
	await _plant()
	var small := _height()
	_player.global_position = FAR
	_clock.now += 5.0
	await wait_physics_frames(3)
	assert_eq(_tree._size, 1, "no story step")
	_player.global_position = Vector3(0, 0.05, 20)
	_story(["sticky_situation", "the_truth", "lantern_night"])
	await wait_physics_frames(3)
	assert_eq(_tree._size, 1, "somebody is near")
	_player.global_position = FAR
	await wait_physics_frames(3)
	assert_eq(_tree._size, 2, "one size at a time")
	assert_almost_eq(_height(), 0.55, 0.03)
	_clock.now += 0.9
	await wait_physics_frames(3)
	assert_eq(_tree._size, 2, "not a whole day")
	await _replant()
	assert_eq(_tree._size, 2)
	assert_almost_eq(_height(), 0.55, 0.03, "saved")
	await wait_physics_frames(3)
	_clock.now += 0.15
	await wait_physics_frames(3)
	assert_eq(_tree._size, 3, "the hours before the save count")
	assert_almost_eq(_height(), 0.7, 0.03)
	assert_almost_eq(small, 0.4, 0.04)
	_clock.now += 9.0
	await wait_physics_frames(3)
	assert_eq(_tree._size, 3)


func test_each_stage_says_its_own_and_nothing_early() -> void:
	var stages: Array = [["sticky_situation"], ["sticky_situation", "the_summit", "jigoku_no_shima"], ["sticky_situation", "the_truth"], ["sticky_situation", "the_truth", "lantern_night"]]
	await _plant()
	for i in stages.size():
		var done: Array[String] = []
		done.assign(stages[i])
		_story(done)
		assert_true(_tree._next_line() in SleepingTree.LINES[[0, 0, 1, 2][i]])
	_tree._size = 2
	assert_eq(_tree._next_line(), SleepingTree.GROWN_LINES[1], "he tells of the sapling once")
	assert_ne(_tree._next_line(), SleepingTree.GROWN_LINES[1])


func test_the_blossom_opens_with_the_first_touch_after_lantern_night() -> void:
	_story(["sticky_situation", "the_truth"])
	await _plant()
	assert_false(_tree._blossom.visible)
	_story(["sticky_situation", "the_truth", "lantern_night"])
	Missions.changed.emit()
	assert_true(_tree._blossom.visible)
	var petal: Node3D = _tree._petal_rests.keys()[0]
	assert_gt(petal.basis.get_rotation_quaternion().angle_to(_tree._petal_rests[petal].get_rotation_quaternion()), 1.0, "a closed bud")
	Inventory.add(&"tree_sap", 1)
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	Missions._popups.clear()
	Fixtures.close_popup()
	await _touch_through()
	assert_false(_tree._acorn_seen, "one thing at a time")
	assert_true(_tree._bloomed)
	assert_eq(_tree._line.text, SleepingTree.BLOSSOM_LINE)
	assert_lt(petal.basis.get_rotation_quaternion().angle_to(_tree._petal_rests[petal].get_rotation_quaternion()), 0.4, "open")
	await _replant()
	petal = _tree._petal_rests.keys()[0]
	assert_lt(petal.basis.get_rotation_quaternion().angle_to(_tree._petal_rests[petal].get_rotation_quaternion()), 0.4, "stays open")
	assert_true(_tree._petals.emitting)


func test_a_hit_before_his_hand_lands_keeps_the_blossom_for_later() -> void:
	_story(["sticky_situation", "the_truth", "lantern_night"])
	await _plant()
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	_tree.touch(_player)
	await wait_seconds(0.4)
	_player.hurtbox.take_hit(10.0, Vector3(0, 0, 4))
	assert_false(_tree.is_busy())
	assert_false(_resaved()["bloomed"])


func test_leaving_in_the_middle_of_a_touch_is_quiet() -> void:
	_story(["sticky_situation"])
	await _plant()
	Inventory.add(&"tree_sap", 1)
	_player.global_position = Vector3(0.3, 0.05, -1.6)
	await wait_physics_frames(5)
	_tree.touch(_player)
	await wait_seconds(0.9)
	_root.free()
	await wait_physics_frames(3)
	assert_engine_error_count(0)
	_root = Node3D.new()
	add_child_autofree(_root)


func test_his_words_wait_for_a_mission_on_screen() -> void:
	_story(["sticky_situation"])
	await _plant()
	assert_true(await Fixtures.wait_for(get_tree(), Missions.is_moment_showing, 4.0))
	_tree._say("Later")
	await wait_physics_frames(3)
	assert_false(_tree._words.visible)
	Missions._popups.clear()
	Fixtures.close_popup()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _tree._words.visible, 4.0))
	assert_eq(_tree._line.text, "Later")


func _walk(way: Vector3) -> void:
	var local := way.normalized().rotated(Vector3.UP, -_player.spring_arm_pivot.global_rotation.y)
	for pair: Array in [[&"left", -local.x], [&"right", local.x], [&"forward", -local.z], [&"back", local.z]]:
		if pair[1] > 0.01:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func test_his_roots_stop_the_hero_and_hold_nobody() -> void:
	_story(["sticky_situation"])
	await _plant()
	var space := _tree.get_world_3d().direct_space_state
	for i in 12:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12)
		_player.global_position = out * 3.0 + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
		for k in 80:
			_walk(-out)
			await get_tree().physics_frame
		var from := _player.global_position
		var shin := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.12
		shin.shape = ball
		shin.transform.origin = from + Vector3.UP * 0.3
		shin.exclude = [_player.get_rid()]
		assert_eq(space.intersect_shape(shin, 4).filter(func(hit: Dictionary) -> bool: return hit.collider == _tree).size(), 0, "no leg inside a root, from side %d" % i)
		for k in 50:
			_walk(out)
			await get_tree().physics_frame
		for action: StringName in [&"left", &"right", &"forward", &"back"]:
			Input.action_release(action)
		assert_gt((_player.global_position - from).dot(out), 0.8, "and away again, from side %d" % i)
