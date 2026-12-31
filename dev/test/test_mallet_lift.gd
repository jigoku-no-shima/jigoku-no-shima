extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MAP := preload("res://levels/map/map.tscn")
const QUEST := &"foul_water"
const MALLET := &"wooden_mallet"
const LiftPose := preload("res://characters/player/lift_pose.gd")
const PULLING := 1.1
const SWINGING := 2.1
const BEFORE: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work"]

var _missions: Dictionary
var _inventory: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_dialogue()
	Missions.load_state({"active": []})
	Inventory.load_state({})


func _done(more: Array) -> Array:
	return BEFORE + more


func _at_step(step: int) -> Dictionary:
	return {"active": ["foul_water"], "done": _done(["shore_pests"]), "steps": {"foul_water": step}}


func _map() -> Node3D:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	return map


func _take(spot: Node, player: Player) -> void:
	spot.start_dialogue(player)
	assert_true(player.is_talking, "busy lifting it")
	assert_false(spot.is_interactable())
	assert_eq(Inventory.count(MALLET), 0, "not before it is up")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Missions.has_popups() or Dialogue.active, 12.0), "told what he got")
	Missions._popups.clear()
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	get_tree().paused = false
	assert_false(player.is_talking, "free again")


func _start_lift(gear: Array[StringName] = []) -> Node:
	var map := await _map()
	Missions.load_state(_at_step(2))
	Missions._popups.clear()
	var player: Player = map.get_node(^"Player")
	var spot := map.get_node(^"Bathhouse/Mallet")
	player.global_position = spot.global_position + Vector3(0.3, -0.6, 0.9)
	for id in gear:
		Inventory.add(id, 1)
		player.equip(id)
	await wait_physics_frames(5)
	spot.start_dialogue(player)
	return map


func _reach(spot: Node, moment: float) -> void:
	assert_true(await wait_until(func() -> bool: return spot._act != null and spot._act.time >= moment, 10.0), "gets as far as %.2f" % moment)


func _pass_box() -> void:
	for i in 40:
		Missions._popups.clear()
		await get_tree().process_frame


func _is_armed_with(player: Player, id: StringName) -> bool:
	return player.equipment.is_equipped(Items.get_item(id) as EquipmentData)


func test_a_hit_before_the_mallet_is_loose_leaves_it_there() -> void:
	var map := await _start_lift([&"sword", &"shield"])
	var spot := map.get_node(^"Bathhouse/Mallet")
	var player: Player = map.get_node(^"Player")
	var rest: Transform3D = spot._rest
	assert_false(player.is_armed(), "hands free for the handle")
	await _reach(spot, PULLING)
	player.stats.take_damage(1.0)
	await _pass_box()
	assert_eq(Inventory.count(MALLET), 0)
	assert_false(player.is_talking)
	assert_true(_is_armed_with(player, &"sword"), "takes his sword again")
	assert_true(_is_armed_with(player, &"shield"))
	assert_true(spot.visible)
	assert_true(spot.get_node(^"Model").transform.is_equal_approx(rest), "stands as before")
	assert_true(spot.is_interactable())
	await _take(spot, player)
	assert_eq(Missions.step_number(QUEST), 3)


func test_a_hit_during_the_swing_keeps_the_mallet() -> void:
	var map := await _start_lift()
	var spot := map.get_node(^"Bathhouse/Mallet")
	var player: Player = map.get_node(^"Player")
	await _reach(spot, SWINGING)
	player.stats.take_damage(1.0)
	await _pass_box()
	assert_eq(Inventory.count(MALLET), 1)
	assert_true(_is_armed_with(player, MALLET))
	assert_true(player.equipment.weapon_model().is_visible_in_tree())
	assert_true(player.equipment.weapon_model().transform.is_equal_approx(Transform3D.IDENTITY))
	assert_false(spot.visible)
	assert_false(player.is_talking)
	assert_eq(Missions.step_number(QUEST), 3)


func test_a_death_while_pulling_loses_nothing() -> void:
	var map := await _start_lift([&"katana"])
	var spot := map.get_node(^"Bathhouse/Mallet")
	var player: Player = map.get_node(^"Player")
	await _reach(spot, PULLING)
	player.stats.take_damage(10000.0)
	await _pass_box()
	assert_eq(Inventory.count(MALLET), 0)
	assert_eq(Inventory.count(&"katana"), 1)
	assert_true(_is_armed_with(player, &"katana"))
	assert_eq(player.state_machine.current_state.name, &"Dead")
	assert_true(spot.is_interactable())


func test_a_save_in_the_middle_of_the_lift_goes_on() -> void:
	for moment: float in [PULLING, SWINGING]:
		var map := await _start_lift()
		var spot := map.get_node(^"Bathhouse/Mallet")
		await _reach(spot, moment)
		var bag := Inventory.save_state()
		var quest := Missions.save_state()
		var state: Dictionary = spot.save_state()
		map.queue_free()
		await wait_process_frames(3)
		Inventory.load_state(bag)
		Missions.load_state(quest)
		var again := await _map()
		var other := again.get_node(^"Bathhouse/Mallet")
		other.load_state(state)
		var got := moment > LiftPose.LOOSE
		assert_eq(Inventory.count(MALLET), 1 if got else 0)
		assert_eq(Missions.step_number(QUEST), 3 if got else 2)
		assert_eq(other.is_interactable(), not got, "never both and never neither")
		again.queue_free()
		await wait_process_frames(2)
		Inventory.load_state({})


func test_a_pause_holds_the_lift() -> void:
	var map := await _start_lift()
	var spot := map.get_node(^"Bathhouse/Mallet")
	await _reach(spot, PULLING)
	get_tree().paused = true
	var before: float = spot._act.time
	var end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
	assert_eq(spot._act.time, before)
	get_tree().paused = false
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return spot._act == null, 10.0))
	await _pass_box()
	assert_eq(Inventory.count(MALLET), 1)


func test_what_he_carries_is_set_down_first() -> void:
	var map := await _map()
	Missions.load_state(_at_step(2))
	Missions._popups.clear()
	var player: Player = map.get_node(^"Player")
	var spot := map.get_node(^"Bathhouse/Mallet")
	player.global_position = spot.global_position + Vector3(0.3, -0.6, 0.9)
	var cube: CarryItem = map.get_node(^"Cave/SmithingCube")
	player.pick_up(cube)
	assert_true(player.is_holding())
	spot.start_dialogue(player)
	assert_false(player.is_holding())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return spot._act == null, 12.0))
	await _pass_box()
	assert_true(_is_armed_with(player, MALLET))
	assert_true(is_instance_valid(cube) and cube.is_inside_tree())


func test_he_gets_there_from_every_side_and_his_fists_stay_on_the_handle() -> void:
	var map := await _map()
	var spot := map.get_node(^"Bathhouse/Mallet")
	var player: Player = map.get_node(^"Player")
	var skeleton: Skeleton3D = player.get_node(^"Armature/Skeleton3D")
	var model: Node3D = spot.get_node(^"Model")
	var worst := {"off": 0.0, "slid": 0.0}
	var look := func() -> void:
		var act: Node = spot._act
		if act == null or act.time < 0.65:
			return
		for i in 2:
			var arm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm." + ["l", "r"][i]))
			var fist := model.global_transform.affine_inverse() * (arm * Vector3(0.0, 0.19, 0.0))
			worst["off"] = maxf(worst["off"], Vector2(fist.x, fist.z).length())
			worst["slid"] = maxf(worst["slid"], absf(fist.y - [-0.211, -0.058][i]))
	skeleton.skeleton_updated.connect(look)
	for side: float in [0.0, 100.0, 180.0, -60.0, -130.0]:
		Inventory.load_state({})
		Missions.load_state(_at_step(2))
		Missions._popups.clear()
		player.unequip()
		player.global_position = spot.global_position + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(side)) * 1.05 + Vector3.DOWN * 0.3
		await wait_physics_frames(20)
		await _take(spot, player)
		assert_eq(Inventory.count(MALLET), 1, "from %d degrees" % side)
	assert_gt(worst["off"] + worst["slid"], 0.0, "was measured")
	assert_lt(worst["off"], 0.006)
	assert_lt(worst["slid"], 0.006)


func test_it_is_one_slow_pull_with_a_foot_on_the_drum() -> void:
	var map := await _start_lift()
	var spot := map.get_node(^"Bathhouse/Mallet")
	var player: Player = map.get_node(^"Player")
	var skeleton: Skeleton3D = player.get_node(^"Armature/Skeleton3D")
	var model: Node3D = spot.get_node(^"Model")
	assert_between(LiftPose.WHOLE, 2.5, 3.6, "time to see it")
	var gaps: Array[float] = []
	var look := func() -> void:
		var act: Node = spot._act
		if act != null and act.time > LiftPose.FOOT_ON.y and act.time < LiftPose.PULLS:
			var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("foot.r")).origin
			var on := model.global_transform.affine_inverse() * foot
			gaps.append(Vector2(on.y - LiftPose.DRUM, on.z).length() - LiftPose.DRUM_RADIUS - LiftPose.ANKLE)
	skeleton.skeleton_updated.connect(look)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return spot._act == null, 9.0))
	await _pass_box()
	assert_gt(gaps.size(), 0, "was measured")
	for gap in gaps:
		assert_almost_eq(gap, 0.0, 0.02, "sole on the drum")
	assert_true(_is_armed_with(player, MALLET))
	assert_false(player.is_talking)


func test_a_full_bag_leaves_it_there() -> void:
	var map := await _map()
	Missions.load_state(_at_step(2))
	Missions._popups.clear()
	var slots := []
	for i in Inventory.CAPACITY:
		slots.append({"id": "sword", "count": 1})
	Inventory.load_state({"slots": slots})
	var player: Player = map.get_node(^"Player")
	var spot := map.get_node(^"Bathhouse/Mallet")
	player.global_position = spot.global_position + Vector3(0.3, -0.6, 0.9)
	spot.start_dialogue(player)
	assert_null(spot._act)
	assert_false(player.is_talking)
	assert_true(spot.is_interactable())
	assert_eq(Inventory.count(MALLET), 0)
	await _pass_box()
