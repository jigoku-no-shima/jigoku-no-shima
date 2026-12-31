extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const CAT := preload("res://characters/animals/cat.tscn")
const CUBE := preload("res://systems/items/smithing_cube.tscn")
const HISAKO := preload("res://characters/npcs/hisako.tscn")
const ClothPush := preload("res://levels/map/cloth_push.gd")
const PetPose := preload("res://characters/player/pet_pose.gd")
const LAUNDRY := preload("res://assets/village/laundry_line.tscn")
const CHIEF_HOUSE := preload("res://assets/village/chief_house.tscn")
const BANNER := preload("res://assets/village/life/banner_red.tscn")

var _root: Node3D
var _player: Player
var _cat: Node3D


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60, 1, 60)
	shape.position.y = -0.5
	ground.add_child(shape)
	_root.add_child(ground)
	_player = PLAYER.instantiate()
	_player.position = Vector3(0.0, 0.05, 0.9)
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")


func after_each() -> void:
	get_tree().paused = false
	for action: StringName in [&"forward", &"back", &"interact"]:
		Input.action_release(action)


func _add_cat() -> void:
	_cat = CAT.instantiate()
	_cat.position = Vector3(0.0, 0.43, 0.0)
	_root.add_child(_cat)
	await wait_physics_frames(5)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_physics_frames(2)


func _pose() -> PetPose:
	return _player.get_node(^"Armature/Skeleton3D").get_children().filter(func(node: Node) -> bool: return node is PetPose and not node.is_queued_for_deletion()).pop_back()


func test_petting_by_key_holds_him_and_frees_him_every_time() -> void:
	await _add_cat()
	assert_true(Dialogue.prompt_panel.visible if &"prompt_panel" in Dialogue else true)
	for time in 2:
		await _press(&"interact")
		assert_true(_cat.is_petted(), "round %d" % time)
		assert_true(_player.is_talking)
		_cat.start_dialogue(_player)
		assert_eq(_player.get_children().filter(func(node: Node) -> bool: return node is HandAct and not node.is_queued_for_deletion()).size(), 1, "never two")
		var spot := _player.global_position
		await wait_seconds(0.5)
		spot = _player.global_position
		Input.action_press(&"back")
		await wait_seconds(0.8)
		Input.action_release(&"back")
		assert_almost_eq(_player.global_position.distance_to(spot), 0.0, 0.05, "he stands still")
		assert_true(await wait_until(func() -> bool: return not _player.is_talking, 3.0), "free again")
		await wait_physics_frames(3)
		assert_false(_cat.is_petted())
		assert_false(_player.free_look)
	assert_null(_pose())


func test_the_palm_lies_on_the_fur() -> void:
	for spot: Vector3 in [Vector3(0, 0.05, 0.9), Vector3(0.9, 0.05, 0), Vector3(0, 0.05, -0.9), Vector3(-0.8, 0.05, 0.4)]:
		_player.global_position = spot
		await _add_cat()
		_cat.start_dialogue(_player)
		var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
		var gaps: Array[float] = []
		var measure := func() -> void:
			var pose := _pose()
			if pose != null and pose.time > 0.57 and pose.time < 1.0:
				var palm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand.r")) * Vector3(-PetPose.FLESH, PetPose.HEEL, 0.0)
				gaps.append(palm.distance_to(_cat._petted.fur_at(pose._along())[0]))
		_pose().modification_processed.connect(measure)
		await wait_seconds(1.6)
		assert_gt(gaps.size(), 5)
		assert_lt(gaps.max(), 0.03, "from %s" % spot)
		assert_true(await wait_until(func() -> bool: return not _player.is_talking, 3.0))
		_cat.free()
		await wait_physics_frames(2)


func test_a_hit_ends_it_at_once() -> void:
	await _add_cat()
	_cat.start_dialogue(_player)
	await wait_seconds(0.7)
	_player.stats.take_damage(5.0)
	assert_false(_player.is_talking)
	assert_false(_player.free_look)
	assert_false(_cat.is_petted())
	await wait_seconds(0.4)
	assert_null(_pose())


func test_the_camera_turns_while_he_pets() -> void:
	await _add_cat()
	_cat.start_dialogue(_player)
	await wait_seconds(0.5)
	var before := _player.spring_arm_pivot.rotation.y
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(120, 0)
	_player._unhandled_input(event)
	assert_ne(_player.spring_arm_pivot.rotation.y, before)
	_player.stats.take_damage(1.0)
	_player.enter_dialogue()
	before = _player.spring_arm_pivot.rotation.y
	_player._unhandled_input(event)
	assert_eq(_player.spring_arm_pivot.rotation.y, before, "not in a talk")


func test_no_petting_in_a_talk_and_a_save_right_after_is_whole() -> void:
	await _add_cat()
	Dialogue.active = true
	await _press(&"interact")
	assert_false(_cat.is_petted())
	Dialogue.active = false
	_cat.start_dialogue(_player)
	await wait_seconds(0.6)
	var during := JSON.stringify(_player.save_state())
	assert_true(await wait_until(func() -> bool: return not _player.is_talking, 3.0))
	assert_eq(JSON.stringify(_player.save_state()), during, "nothing of the petting is saved")
	_player.load_state(JSON.parse_string(during))
	assert_false(_player.is_talking)


func test_no_petting_with_full_arms_and_weapon_comes_back() -> void:
	await _add_cat()
	assert_true(_cat.is_interactable())
	var cube: CarryItem = CUBE.instantiate()
	_root.add_child(cube)
	_player.pick_up(cube)
	assert_false(_cat.is_interactable())
	_player.drop_held_item()
	for item in Items.all():
		Inventory.add(item.id, item.max_stack)
	_player.equip(&"katana")
	await wait_physics_frames(3)
	_cat.start_dialogue(_player)
	var model := _player.equipment.weapon_model()
	assert_not_null(model)
	assert_true(await wait_until(func() -> bool: return not _player.is_talking, 4.0))
	assert_true(model.visible)


func test_the_broom_raises_dust_only_while_she_sweeps() -> void:
	var hisako: NPC = HISAKO.instantiate()
	hisako.position = Vector3(5, 0, 0)
	_root.add_child(hisako)
	var dust := hisako.get_node(^"BroomDust") as GPUParticles3D
	var on := 0
	var frames := 0
	var end := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		frames += 1
		on += 1 if dust.emitting else 0
	assert_between(float(on) / frames, 0.04, 0.97)
	hisako._talking = true
	await wait_process_frames(4)
	assert_false(dust.emitting, "not while she does something else")


func _swings(model: PackedScene, low: float, from: Vector3, way: StringName, seconds: float) -> Array[float]:
	var cloth := model.instantiate() as Node3D
	cloth.position.y = low
	_root.add_child(cloth)
	var push := ClothPush.new()
	_root.add_child(push)
	_player.global_position = from
	await wait_physics_frames(3)
	assert_eq(push._cloths.size(), 1)
	var seen: Array[float] = []
	Input.action_press(way)
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		seen.append(push._cloths[0].swing)
	Input.action_release(way)
	_player.global_position = Vector3(0, 0.05, 20)
	await wait_seconds(4.0)
	assert_eq(push._cloths[0].swing, 0.0, "hangs still again")
	assert_eq(push._moving.size(), 0)
	return seen


func test_laundry_and_banner_swing_the_way_he_walks_and_back() -> void:
	_player.spring_arm_pivot.rotation.y = 0.0
	var laundry := await _swings(LAUNDRY, -0.12, Vector3(-0.3, 0.05, 1.5), &"forward", 1.5)
	assert_lt(laundry.min(), -0.3, "pushed ahead of him")
	assert_gt(laundry.max(), 0.05, "swings past its rest")
	_root.get_node(^"LaundryLine").free()
	_root.get_children().filter(func(node: Node) -> bool: return node.get_script() == ClothPush).map(func(node: Node) -> void: node.free())
	var banner := await _swings(BANNER, -0.4, Vector3(0.4, 0.05, -1.5), &"back", 1.5)
	assert_gt(banner.max(), 0.3)


func test_a_blow_swings_a_banner_away_from_the_fighter() -> void:
	var banner := BANNER.instantiate() as Node3D
	banner.position.y = -0.4
	_root.add_child(banner)
	var push := ClothPush.new()
	_root.add_child(push)
	_player.global_position = Vector3(0.4, 0.05, 0.9)
	await wait_physics_frames(3)
	assert_eq(push._cloths[0].swing, 0.0)
	var hitbox := _player.find_children("*", "HitboxComponent", true, false)[0] as HitboxComponent
	hitbox.activate()
	await wait_physics_frames(6)
	hitbox.deactivate()
	assert_lt(push._cloths[0].swing, -0.1)


func test_a_removed_banner_leaves_the_others_swinging() -> void:
	for low: float in [-0.4, 6.0]:
		var banner := BANNER.instantiate() as Node3D
		banner.position.y = low
		_root.add_child(banner)
	var push := ClothPush.new()
	_root.add_child(push)
	_player.global_position = Vector3(0.0, 0.05, 20.0)
	await wait_physics_frames(3)
	assert_eq(push._cloths.size(), 2)
	push._cloths[1].meshes[0].free()
	_player.global_position = Vector3(0.4, 0.05, 1.5)
	await wait_physics_frames(ClothPush.LOOK_EVERY + 2)
	assert_true(push._cloths[0] in push._moving)


func test_the_map_has_cloths_that_swing() -> void:
	var map: Node3D = load("res://levels/map/map.tscn").instantiate()
	var push := map.get_node(^"ClothPush")
	push._collect()
	var names: Array = push._cloths.map(func(cloth: Object) -> String: return cloth.meshes[0].name)
	for wanted: String in ["laundry_line", "stall_noren", "noren", "banner_red", "banner_torn", "banner_burnt", "chief_rope"]:
		assert_true(wanted in names, wanted)
	map.free()


func test_a_swept_leaf_drops_off_a_step_and_lies_on_the_ground() -> void:
	var hisako := HISAKO.instantiate() as Node3D
	hisako.position = Vector3(10.0, 0.6, 10.0)
	_root.add_child(hisako)
	var tread := StaticBody3D.new()
	tread.collision_layer = 8193
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.4, 0.1, 0.4)
	tread.add_child(shape)
	tread.position = Vector3(10.0, 0.3, 11.3)
	_root.add_child(tread)
	await wait_physics_frames(3)
	var leaves: Node = hisako.get_node(^"Leaves")
	var leaf: Object = leaves._leaves[0]
	leaf.at = Vector3(10.0, 0.4, 11.3)
	leaf.speed = Vector3(-0.8, 0.0, 0.8)
	leaf.ground = 0.6
	leaf.still = false
	for i in 600:
		leaves._move(leaf, 1.0 / 60.0)
	assert_gt((leaf.at - tread.position).slide(Vector3.UP).length(), 0.3, "swept past the step")
	assert_almost_eq(leaf.at.y, 0.004, 0.01)


func test_the_chiefs_rope_gives_way_and_stops_a_jump() -> void:
	_player.global_position = Vector3(0.0, 0.05, 20.0)
	var house := CHIEF_HOUSE.instantiate() as Node3D
	_root.add_child(house)
	var push := ClothPush.new()
	_root.add_child(push)
	var camera := Camera3D.new()
	_root.add_child(camera)
	camera.position = Vector3(0.0, 2.0, 8.0)
	camera.make_current()
	await wait_physics_frames(3)
	var rope: Object = push._cloths.filter(func(cloth: Object) -> bool: return cloth.half > 0.0)[0]
	_player.global_position = Vector3(-0.3, 1.5, 3.49)
	await wait_physics_frames(ClothPush.LOOK_EVERY + 1)
	var most := 0.0
	for i in 20:
		_player.global_position = Vector3(-0.3, 1.5, 3.49)
		_player.velocity = Vector3(0.0, 0.0, -4.0)
		_player.move_and_slide()
		await wait_physics_frames(1)
		most = maxf(most, absf(rope.bow.x))
	assert_gt(_player.global_position.z, 3.24, "he does not go through it")
	assert_gt(most, 0.08, "it gives way")
	_player.global_position = Vector3(0.0, 0.7, 5.5)
	assert_true(await wait_until(func() -> bool: return rope.bow.length() < 0.01, 4.0), "and hangs straight again")
