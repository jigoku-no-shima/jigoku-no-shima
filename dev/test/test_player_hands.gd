extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUBE := preload("res://systems/items/smithing_cube.tscn")
const CatchAct := preload("res://characters/player/catch_act.gd")
const SecretAct := preload("res://levels/map/secrets/act.gd")
const OWN_VIEW := 0.02

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	_root.add_child(ground)
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")


func after_each() -> void:
	get_tree().paused = false
	Input.action_release(&"forward")


func _acts() -> int:
	return _player.get_children().filter(func(node: Node) -> bool: return node is HandAct and not node.is_queued_for_deletion()).size()


func _poses() -> int:
	return _player.get_node(^"Armature/Skeleton3D").find_children("*", "SkeletonModifier3D", false, false).size()


func test_every_act_frees_him_and_leaves_nothing_behind() -> void:
	var before := _poses()
	for clip in HandAct.ACTS.get_animation_list():
		HandAct.quick(_player, clip, Vector3(0, 0, -1), 0.2)
		assert_true(_player.is_talking, clip)
		assert_true(await wait_until(func() -> bool: return _acts() == 0, 4.0), "%s ends" % clip)
		assert_false(_player.is_talking, clip)
		assert_eq(_player.state_machine.current_state.name, &"Idle")
	await wait_process_frames(3)
	assert_eq(_poses(), before)


func test_a_hit_ends_an_act_and_frees_him() -> void:
	var act := HandAct.quick(_player, &"chest", Vector3(0, 0, -1), 1.0)
	var ended := []
	act.ended.connect(func(whole: bool) -> void: ended.append(whole))
	await wait_physics_frames(5)
	_player.stats.take_damage(1.0)
	assert_eq(ended, [false])
	assert_false(_player.is_talking)


func test_a_drawn_katana_is_seen_again_after_an_act(state: StringName = use_parameters([&"Block", &"Attack"])) -> void:
	Inventory.add(&"katana", 1)
	_player.equip(&"katana")
	_player.state_machine.change_state(state)
	_player.equipment.set_drawn(true)
	HandAct.quick(_player, &"chest", Vector3(0, 0, -1), 0.3)
	assert_true(await wait_until(func() -> bool: return _acts() == 0, 4.0))
	assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.waist_left)
	assert_true(_player.equipment.weapon_model().visible)


func test_moving_ends_a_prayer() -> void:
	HandAct.quick(_player, &"pray", Vector3(0, 0, -1))
	await wait_physics_frames(5)
	assert_eq(_acts(), 1)
	Input.action_press(&"forward")
	await wait_seconds(0.4)
	assert_eq(_acts(), 0)
	assert_eq(_player.state_machine.current_state.name, &"Walk")


func test_a_second_act_replaces_the_first() -> void:
	HandAct.quick(_player, &"chest", Vector3(0, 0, -1), 1.0)
	await wait_physics_frames(3)
	HandAct.quick(_player, &"pray", Vector3(0, 0, -1))
	await wait_seconds(0.3)
	assert_eq(_acts(), 1)
	assert_false(_player.is_talking)


func test_a_lifted_cube_is_held_at_once_and_arrives_in_his_arms() -> void:
	var cube: CarryItem = CUBE.instantiate()
	_root.add_child(cube)
	cube.global_position = _player.global_position + Vector3(0, 0.15, -0.6)
	assert_true(_player.pick_up(cube))
	assert_true(_player.is_holding())
	await wait_seconds(0.8)
	assert_almost_eq(cube.position.length(), 0.0, 0.04)
	assert_eq(float(_player.anim_tree.get("parameters/Hold/blend_amount")), 1.0)
	_player.drop_held_item()
	await wait_seconds(0.3)
	assert_eq(float(_player.anim_tree.get("parameters/Hold/blend_amount")), 0.0)


func test_a_cube_dropped_while_it_is_lifted_stays_dropped() -> void:
	var cube: CarryItem = CUBE.instantiate()
	_root.add_child(cube)
	cube.global_position = _player.global_position + Vector3(0, 0.15, -0.6)
	_player.pick_up(cube)
	await wait_seconds(0.25)
	_player.drop_held_item()
	await wait_seconds(0.6)
	assert_false(cube.is_held)
	assert_lt(cube.global_position.distance_to(_player.global_position), 3.0)
	assert_gt(cube.global_position.length(), 0.3)


func test_an_offer_is_held_out_while_the_talk_pauses_the_game() -> void:
	_player.offer(&"cliff_flower")
	assert_eq(_acts(), 0, "waits for the talk")
	_player.enter_dialogue()
	get_tree().paused = true
	assert_eq(_acts(), 1)
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	assert_eq(skeleton.process_mode, Node.PROCESS_MODE_ALWAYS)
	var from := Time.get_ticks_msec()
	while _acts() > 0 and Time.get_ticks_msec() - from < 4000:
		await get_tree().process_frame
	assert_eq(_acts(), 0, "over although the game is paused")
	get_tree().paused = false
	_player.exit_dialogue()
	await wait_process_frames(2)
	assert_eq(skeleton.process_mode, Node.PROCESS_MODE_INHERIT)


func _act(kind: String) -> Node:
	match kind:
		"catch":
			return CatchAct.begin(_player, Vector3(0, 0, -3))
		"secret":
			return SecretAct.start(_root, _player, SecretAct.CLIPS.get_animation_list()[0], _player.global_position, Vector3.FORWARD, 1.0, 2.0, 1.0, Vector3(0, 1, -1))
	return HandAct.quick(_player, &"chest", Vector3(0, 0, -1), 0.2)


func test_an_act_leaves_no_camera_and_never_moves_the_view(kind: String = use_parameters(["chest", "catch"])) -> void:
	await wait_seconds(0.5)
	var act: HandAct = _act(kind)
	var camera: Camera3D = act._camera
	var view := _player.camera.global_position
	var farthest := 0.0
	for i in 400:
		await get_tree().process_frame
		assert_true(_player.camera.current)
		farthest = maxf(farthest, _player.camera.global_position.distance_to(view))
		if kind == "catch" and i == 20:
			act.stop()
		if not is_instance_valid(act):
			break
	assert_false(is_instance_valid(act), "it ended")
	assert_false(is_instance_valid(camera), "no camera left")
	assert_lt(farthest, OWN_VIEW)
	assert_eq(get_viewport().get_camera_3d(), _player.camera)


func test_leaving_in_the_middle_of_an_act_leaves_no_camera(kind: String = use_parameters(["chest", "catch", "secret"])) -> void:
	var act := _act(kind)
	var camera: Camera3D = act._camera
	await wait_physics_frames(5)
	assert_true(is_instance_valid(act))
	assert_eq(camera.current, kind == "secret")
	_root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(act))
	assert_false(is_instance_valid(camera), "no camera left")
	assert_engine_error_count(0)


func _add_cube(at: Vector3) -> CarryItem:
	var cube: CarryItem = CUBE.instantiate()
	_root.add_child(cube)
	cube.global_position = at
	return cube


func _add_wall(at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	wall.add_child(shape)
	_root.add_child(wall)
	wall.global_position = at


func _longest_hop(cube: CarryItem, frames: int) -> float:
	var hop := 0.0
	var was := cube.global_position
	for i in frames:
		await get_tree().process_frame
		hop = maxf(hop, cube.global_position.distance_to(was) / maxf(get_process_delta_time(), 1.0 / 60.0) / 60.0)
		was = cube.global_position
	return hop


func test_a_fetched_cube_never_hops_from_any_side(side: int = use_parameters(range(8))) -> void:
	var cube := _add_cube(Vector3(5, 0.15, 5))
	_player.global_position = Vector3(5, 0.05, 5) + Vector3.BACK.rotated(Vector3.UP, TAU * side / 8.0) * 1.2
	_player.armature.rotation.y = side * 1.3
	await wait_physics_frames(3)
	_player.fetch(cube)
	assert_true(_player.is_talking, "stands still for it")
	assert_false(_player.is_holding(), "only once his hands are on it")
	var hop := await _longest_hop(cube, 240)
	assert_lt(hop, 0.05)
	assert_eq(_player.held_item, cube)
	assert_false(_player.is_talking)
	assert_false(_player.free_look)
	assert_lt((_player.carry_pose as SkeletonModifier3D).get(&"missed"), 0.02, "both palms on it")
	_player.put_down_held_item()
	assert_true(_player.is_holding(), "still in his hands on the way down")
	hop = await _longest_hop(cube, 120)
	assert_lt(hop, 0.05)
	assert_false(_player.is_holding())
	assert_false(cube.is_held)
	assert_almost_eq(cube.global_position.y, 0.15, 0.02)
	assert_true(await wait_until(func() -> bool: return _acts() == 0 and not _player.is_talking, 2.0), "free again")


func test_a_hit_before_he_has_it_leaves_it_there_and_after_keeps_it(late: bool = use_parameters([false, true])) -> void:
	var cube := _add_cube(Vector3(0, 0.15, -1.0))
	_player.fetch(cube)
	if late:
		assert_true(await wait_until(_player.is_holding, 3.0))
	else:
		await wait_seconds(0.3)
	_player.stats.take_damage(1.0)
	assert_false(_player.is_talking)
	await wait_seconds(1.0)
	assert_eq(_player.is_holding(), late)
	if not late:
		assert_almost_eq(cube.global_position.distance_to(Vector3(0, 0.15, -1.0)), 0.0, 0.02)
	assert_eq(_acts(), 0)


func test_a_cube_he_cannot_reach_frees_him_again() -> void:
	var cube := _add_cube(Vector3(0, 0.15, -1.1))
	_add_wall(Vector3(0, 1, -0.7), Vector3(6, 2, 0.1))
	await wait_physics_frames(3)
	_player.fetch(cube)
	assert_true(await wait_until(func() -> bool: return not _player.is_talking, 4.0))
	await wait_physics_frames(3)
	assert_false(_player.is_holding())
	assert_eq(_acts(), 0)


func test_dying_while_he_carries_drops_it() -> void:
	var cube := _add_cube(Vector3(0, 0.15, -1.0))
	_player.fetch(cube)
	assert_true(await wait_until(_player.is_holding, 3.0))
	_player.stats.take_damage(9999.0)
	assert_false(cube.is_held)
	await wait_seconds(0.5)
	assert_eq(_acts(), 0)


func test_fetching_in_the_air_waits_for_the_ground() -> void:
	var cube := _add_cube(Vector3(0, 0.15, -1.0))
	_player.state_machine.change_state(&"Jump")
	await wait_physics_frames(6)
	_player.fetch(cube)
	assert_true(await wait_until(_player.is_holding, 4.0))
	assert_true(_player.is_on_floor())


func test_a_given_cube_stays_in_his_hands_until_he_holds_it_out() -> void:
	var cube := _add_cube(Vector3(2, 0.15, 2))
	_player.pick_up(cube)
	var npc: NPC = load("res://characters/npcs/joen.tscn").instantiate()
	npc.position = Vector3(1.0, 0.05, 0.6)
	npc.accepted_item_id = &"smithing_cube"
	_root.add_child(npc)
	await wait_seconds(0.5)
	assert_true(_player.give_held_item_to(npc))
	assert_false(_player.is_holding())
	var from := Time.get_ticks_msec()
	while not Dialogue.active and Time.get_ticks_msec() - from < 4000:
		await get_tree().process_frame
		if not Dialogue.active and _acts() == 0:
			assert_eq(_player._hold_point.get_child_count(), 1, "still there while they turn to each other")
	assert_true(Dialogue.active)
	assert_eq(_acts(), 1, "held out")
	Dialogue.hide_dialogue()
	get_tree().paused = false
	_player.exit_dialogue()
	await wait_seconds(1.5)
	assert_eq(_player._hold_point.get_child_count(), 0)
	assert_eq(_acts(), 0)


func test_a_carried_cube_is_set_down_before_him_and_then_he_talks() -> void:
	var cube := _add_cube(Vector3(4, 0.15, 4))
	_player.pick_up(cube)
	var npc: NPC = load("res://characters/npcs/joen.tscn").instantiate()
	npc.position = Vector3(0.6, 0.05, -1.4)
	npc.accepted_item_id = &"smithing_cube"
	_root.add_child(npc)
	var given := []
	cube.delivered.connect(func(to: Node3D) -> void: given.append(to))
	await wait_seconds(0.8)
	_player.hand_to(npc)
	assert_true(_player.is_holding(), "still his on the way")
	var hop := 0.0
	var was := cube.global_position
	var from := Time.get_ticks_msec()
	while not Dialogue.active and Time.get_ticks_msec() - from < 6000:
		await get_tree().physics_frame
		hop = maxf(hop, cube.global_position.distance_to(was))
		was = cube.global_position
	assert_true(Dialogue.active, "then he talks")
	assert_lt(hop, 0.08)
	assert_eq(given, [npc])
	assert_almost_eq(cube.global_position.y, 0.15, 0.02)
	assert_lt(cube.global_position.distance_to(npc.global_position), 0.7, "at his feet")
	assert_null(npc.gestures._held, "not in his hand as well")
	Dialogue.hide_dialogue()
	get_tree().paused = false
	_player.exit_dialogue()
	await wait_physics_frames(5)
	assert_false(cube.is_interactable())
	assert_false(cube.is_in_group(CarryItem.GROUP))
	_player.global_position = Vector3(60, 0.05, 0)
	_player.settle_camera()
	await wait_seconds(1.0)
	assert_false(is_instance_valid(cube), "gone once he is far away")


func test_a_hit_while_he_brings_it_keeps_it_his() -> void:
	var cube := _add_cube(Vector3(4, 0.15, 4))
	_player.pick_up(cube)
	var npc: NPC = load("res://characters/npcs/joen.tscn").instantiate()
	npc.position = Vector3(0, 0.05, -1.5)
	npc.accepted_item_id = &"smithing_cube"
	_root.add_child(npc)
	await wait_seconds(0.8)
	_player.hand_to(npc)
	await wait_seconds(0.3)
	_player.stats.take_damage(1.0)
	await wait_seconds(1.0)
	assert_eq(_player.held_item, cube)
	assert_false(npc.has_received_item)
	assert_false(_player.is_talking)
	assert_eq(_acts(), 0)
