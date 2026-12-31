extends GutTest

const GATE := preload("res://assets/summit/enma_gate.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const WAYPOINT := preload("res://ui/waypoint/waypoint.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const MAP := preload("res://levels/map/map.tscn")
const GULLY_FOOT := Vector3(179.6, 59.2, 145.6)
const GULLY_LEDGE := Vector3(177.9, 62.4, 151.0)

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	Missions.load_state({"active": []})
	_root = Node3D.new()
	add_child_autofree(_root)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0, 20)
	_root.add_child(_player)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func after_each() -> void:
	Engine.time_scale = 1.0
	if Dialogue.active:
		Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	get_tree().paused = false
	Input.action_release(&"forward")
	Missions.load_state({"active": []})
	Inventory.load_state({})


func _add_gate() -> StaticBody3D:
	var gate := GATE.instantiate()
	_root.add_child(gate)
	await wait_physics_frames(3)
	return gate.get_node(^"Lock")


func _on_the_summit() -> void:
	Inventory.add(&"gate_seal", 1)
	Missions.load_state({"active": ["the_summit"]})


func _swung(lock: Node) -> float:
	return rad_to_deg((lock.get_node(^"../LeftHinge") as Node3D).rotation.y)


func _blocked(lock: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(1, 2, 6), Vector3(1, 2, -6), 1)
	return not lock.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func test_shut_and_sealed_before_gozu_falls() -> void:
	var lock := await _add_gate()
	assert_almost_eq(_swung(lock), 0.0, 0.01)
	assert_true(_blocked(lock))
	assert_true(lock.is_interactable())
	lock.start_dialogue(_player)
	assert_true(Dialogue.active)
	Dialogue.hide_dialogue()
	assert_true(lock.is_interactable())


func test_the_seal_opens_it_in_a_scene() -> void:
	_on_the_summit()
	var eye := Camera3D.new()
	_root.add_child(eye)
	eye.position = Vector3(0, 3, 25)
	eye.current = true
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	var lock := await _add_gate()
	assert_true(_blocked(lock))
	lock.start_dialogue(_player)
	assert_false(lock.is_interactable())
	assert_eq(Inventory.count(&"gate_seal"), 1, "kept until the doors move")
	Engine.time_scale = 4.0
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _swung(lock) > 89.9, 8.0), "opens while the game is paused")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 8.0))
	await wait_physics_frames(2)
	assert_false(_blocked(lock))
	assert_eq(Inventory.count(&"gate_seal"), 0)
	assert_eq(Missions.current_step(&"the_summit").target, &"enma")


func _seal(lock: Node) -> Node3D:
	return lock.get_node(^"../LeftHinge/Slot/Seal")


func test_he_sets_the_seal_before_the_doors_move() -> void:
	_on_the_summit()
	_player.position = Vector3(1.5, 0.05, 2.6)
	_player.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	var lock := await _add_gate()
	assert_true((lock.get_node(^"../LeftHinge/Slot") as Node3D).is_visible_in_tree())
	assert_false(_seal(lock).visible, "an empty slot")
	lock.start_dialogue(_player)
	assert_true(_player.is_talking)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 4.0))
	assert_almost_eq(_player.global_position.x, 0.0, 0.15, "stands in front of the slot")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _seal(lock).visible, 8.0))
	assert_almost_eq(_swung(lock), 0.0, 0.01, "doors still shut")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	assert_almost_eq(_swung(lock), 90.0, 0.1)
	assert_true(_seal(lock).visible, "the seal stays in the door")
	assert_eq(_player.get_node(^"Armature/Skeleton3D/Hands").sides, {}, "his hands are his own again")
	assert_false(_player.is_talking)
	assert_true(_player.camera.current)
	assert_eq(Missions.current_step(&"the_summit").target, &"enma")


func test_the_scene_can_be_skipped(after: float = use_parameters([0.0, 2.2, 4.0])) -> void:
	_on_the_summit()
	_player.position = Vector3(0, 0.05, 1.5)
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	var lock := await _add_gate()
	lock.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 4.0))
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, after + 0.05)
	Input.action_press(&"ui_cancel")
	var skipped := await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 3.0)
	Input.action_release(&"ui_cancel")
	assert_true(skipped)
	assert_almost_eq(_swung(lock), 90.0, 0.1)
	assert_true(_seal(lock).visible)
	assert_false(get_tree().paused)
	assert_false(_player.is_talking)
	assert_true(_player.camera.current)
	assert_almost_eq((cutscene.get_node(^"Bars/Fade") as ColorRect).modulate.a, 0.0, 0.01)
	assert_eq(Inventory.count(&"gate_seal"), 0)
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 1.0)
	assert_almost_eq(_swung(lock), 90.0, 0.1)


func test_his_torch_makes_room_and_burns_again(skipped: bool = use_parameters([false, true])) -> void:
	_on_the_summit()
	Inventory.add(&"torch", 1)
	_player.equip(&"torch")
	var torch := _player.equipment.waist_right.get_child(0) as Node3D
	var flame := torch.get_node(^"Flame") as Node3D
	var light := torch.get_node(^"OmniLight3D") as OmniLight3D
	var hung := torch.transform
	var burning := flame.transform
	var color := light.light_color
	_player.position = Vector3(0, 0.05, 1.5)
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	var lock := await _add_gate()
	lock.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_instance_valid(lock._act) and lock._act.time > 0.9, 6.0))
	assert_false(flame.visible, "out before his hand gets there")
	assert_gt(torch.basis.get_rotation_quaternion().angle_to(hung.basis.get_rotation_quaternion()), 1.0, "swung aside")
	assert_not_null(_player.equipment.get_equipped(&"waist_right"), "still his")
	if skipped:
		Input.action_press(&"ui_cancel")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	Input.action_release(&"ui_cancel")
	await wait_seconds(1.5)
	assert_true(flame.visible)
	assert_true(flame.transform.is_equal_approx(burning))
	assert_true(torch.transform.is_equal_approx(hung))
	assert_eq(light.light_color, color)
	assert_true((torch.get_node(^"Embers") as GPUParticles3D).emitting)
	assert_false(torch.has_node(^"Aside"))


func test_he_stands_before_the_slot_and_lays_both_hands_on_the_seal(start: Vector3 = use_parameters([Vector3(3.8, 0.05, 2.2), Vector3(-3.8, 0.05, 2.2), Vector3(0.6, 0.05, 1.2), Vector3(0, 0.05, 4.2)])) -> void:
	await _set_it_from(start, false)


func test_something_in_his_way_does_not_stop_him() -> void:
	await _set_it_from(Vector3(0, 0.05, 3.6), true)


func _set_it_from(start: Vector3, wall: bool) -> void:
	_on_the_summit()
	_player.position = start
	_player.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	for part: Array in [[Vector3(0, -0.5, 0), Vector3(40, 1, 40)], [Vector3(0, 0.5, 2.4), Vector3(3, 1, 0.3)]].slice(0, 2 if wall else 1):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = part[1]
		body.add_child(shape)
		body.position = part[0]
		_root.add_child(body)
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	var lock := await _add_gate()
	lock.get_parent().scale = Vector3.ONE * 0.64
	await wait_physics_frames(2)
	assert_true((_player.get_node(^"Armature/Skeleton3D/WornSeal") as Node3D).visible, "on his back")
	lock.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_instance_valid(lock._act), 6.0))
	var spot: Vector3 = lock._spot()
	assert_almost_eq(Vector2(_player.global_position.x - spot.x, _player.global_position.z - spot.z).length(), 0.0, 0.06)
	assert_almost_eq(angle_difference(_player.armature.global_rotation.y, 0.0), 0.0, 0.2, "faces the gate")
	var act: Node = lock._act
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return act.time > act.REACH_BACK + 0.1, 4.0))
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var held := func() -> Basis: return (skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.find_bone("hand.r")).basis).orthonormalized().inverse() * act.seal.global_basis.orthonormalized()
	var holds: Array[Basis] = []
	var tip := func(bone: String) -> Vector3: return act.seal.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * Vector3(0.0, 0.016, 0.0))
	var tips: Array[Vector3] = []
	var watch := func() -> void:
		holds.append(held.call())
		tips.append(tip.call("thumb3.r"))
		tips.append(tip.call("middle3.r"))
	skeleton.skeleton_updated.connect(watch)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return act.time > act.ROUND, 4.0))
	skeleton.skeleton_updated.disconnect(watch)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return act.time > act.HOME, 8.0))
	assert_gt(holds.size(), 10)
	for hold in holds:
		assert_lt(rad_to_deg(hold.get_rotation_quaternion().angle_to(holds[0].get_rotation_quaternion())), 8.0, "the seal turns only with his hand")
	for i in range(10, tips.size(), 2):
		assert_gt(tips[i].z, 0.0, "thumb over the front")
		assert_lt(tips[i + 1].z, 0.0, "fingers behind it")
		assert_lt(Vector2(tips[i].x, tips[i].y).length(), 0.203, "thumb over the edge")
		assert_lt(Vector2(tips[i + 1].x, tips[i + 1].y).length(), 0.19, "fingers over the edge")
	assert_lt(act._hands.missed, 0.03, "both palms on the seal")
	assert_eq(Inventory.count(&"gate_seal"), 1, "his until the doors move")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing() and not _player.is_talking, 15.0))
	assert_eq(Inventory.count(&"gate_seal"), 0)
	assert_false((_player.get_node(^"Armature/Skeleton3D/WornSeal") as Node3D).visible)
	assert_false(get_tree().paused)


func test_dying_on_the_way_to_the_slot_keeps_the_seal() -> void:
	_on_the_summit()
	var lock := await _add_gate()
	lock.start_dialogue(_player)
	_player.stats.take_damage(9999.0)
	await wait_physics_frames(3)
	assert_true(lock.is_interactable())
	assert_eq(Inventory.count(&"gate_seal"), 1)


func test_stays_open_after_loading() -> void:
	Missions.load_state({"active": ["the_summit"], "steps": {"the_summit": 1}})
	var lock := await _add_gate()
	assert_almost_eq(_swung(lock), 90.0, 0.01)
	assert_true(_seal(lock).visible)
	assert_false(lock.is_interactable())


func test_stays_open_once_the_mission_is_done() -> void:
	Missions.load_state({"active": [], "done": ["the_summit", "jigoku_no_shima", "the_truth"]})
	var lock := await _add_gate()
	assert_almost_eq(_swung(lock), 90.0, 0.01)


func test_an_old_save_already_inside_is_not_shut_in() -> void:
	_on_the_summit()
	_player.position = Vector3(2, 0, -20)
	var lock := await _add_gate()
	assert_almost_eq(_swung(lock), 90.0, 0.01)
	assert_eq(Missions.current_step(&"the_summit").target, &"enma")


func test_an_old_save_with_enma_beaten_finishes_the_mission() -> void:
	Missions.load_state({"active": ["the_summit", "the_truth"], "done": ["jigoku_no_shima"]})
	var lock := await _add_gate()
	assert_true(Missions.is_done(&"the_summit"))
	assert_true(&"the_truth" in Missions.active())
	assert_almost_eq(_swung(lock), 90.0, 0.01)


func test_waypoint_points_at_the_gate_then_at_nothing_else() -> void:
	_on_the_summit()
	var lock := await _add_gate()
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	assert_eq(waypoint.find_target(Missions.current_step(&"the_summit")), lock)


func _add_map() -> Node3D:
	var map := MAP.instantiate() as Node3D
	map.get_node(^"Player").free()
	for node in map.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and not script.is_tool():
			node.set_script(null)
	_root.add_child(map)
	return map


func _press_jump(down: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"jump"
	event.pressed = down
	Input.parse_input_event(event)


func _climbs_the_gully() -> bool:
	_player.global_position = GULLY_FOOT
	_player.velocity = Vector3.ZERO
	await wait_physics_frames(10)
	_player.run_toggled = true
	Input.action_press(&"forward")
	for i in 180:
		_player.spring_arm_pivot.rotation.y = _player.yaw_toward(GULLY_LEDGE)
		_press_jump(i % 20 == 6)
		await get_tree().physics_frame
		if _player.is_on_floor() and _player.global_position.y > 62.0:
			break
	_press_jump(false)
	Input.action_release(&"forward")
	return _player.global_position.y > 62.0


func test_the_gully_beside_the_trail_leads_nowhere() -> void:
	var map := _add_map()
	_player.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_physics_frames(3)
	var wall := map.get_node(^"Summit/GullyWall")
	assert_true(wall.is_in_group(&"camera_ignore"))
	assert_false(await _climbs_the_gully(), "shut")
	_player.equip(&"frog_hat")
	assert_false(await _climbs_the_gully(), "shut with the Frog Hat")
	_player.equip(&"frog_hat")
	wall.free()
	assert_true(await _climbs_the_gully(), "only the wall stops him")
