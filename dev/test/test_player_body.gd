extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")

var _root: Node3D
var _player: Player
var _scarf: Scarf
var _max_fps := Engine.max_fps


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	_root.add_child(ground)
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	_scarf = _player.get_node(^"Armature/Skeleton3D/Scarf")
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")


func after_each() -> void:
	get_tree().paused = false
	Input.action_release(&"block")
	Input.action_release(&"forward")
	Engine.max_fps = _max_fps


func after_all() -> void:
	Inventory.load_state({})


func _guard_clip() -> StringName:
	var tree := _player.anim_tree.tree_root as AnimationNodeBlendTree
	return (tree.get_node(&"BlockClip") as AnimationNodeAnimation).animation


func _guards_both_arms() -> bool:
	var guard := (_player.anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Block") as AnimationNodeBlend2
	return Player.GUARD_ARMS.all(guard.is_path_filtered)


func _hangs_well(label: String) -> void:
	for tail in Scarf.REST.size():
		var joints: PackedVector3Array = (_scarf._tails[tail].material_override as ShaderMaterial).get_shader_parameter(&"joints")
		for joint in Scarf.JOINTS:
			assert_lt(joints[joint].distance_to(Scarf.REST[tail][0]), Scarf.LENGTHS[tail] + 0.08, "%s: tail %d joint %d stays on" % [label, tail, joint])
			var spot := _scarf.get_global_transform_interpolated() * joints[joint]
			assert_gt(spot.y, _player.get_global_transform_interpolated().origin.y, "%s: above the ground" % label)


func test_bare_hands_have_a_guard_of_their_own() -> void:
	assert_eq(_guard_clip(), &"moves/guard_fists")
	assert_true(_guards_both_arms(), "both arms go up")
	assert_true((_player.get_node(^"AnimationPlayer") as AnimationPlayer).has_animation(&"moves/guard_fists"))
	_player.set_blocking(true)
	assert_eq(_player.hurtbox.damage_multiplier, 0.6, "as strong as before")
	assert_eq(_player.parry_window(), 0.0)
	_player.set_blocking(false)


func test_a_shield_or_a_weapon_keeps_its_guard() -> void:
	for id: StringName in [&"shield", &"iron_shield", &"sword", &"tanto", &"rice_ball"]:
		_player.equipment.equip(Items.get_item(id) as EquipmentData)
		assert_eq(_guard_clip(), &"block", String(id))
		assert_false(_guards_both_arms(), String(id))
		_player.equipment.unequip_all()
		assert_eq(_guard_clip(), &"moves/guard_fists", "after %s" % id)


func test_the_bare_guard_lifts_both_fists() -> void:
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	_player.state_machine.change_state(&"Block")
	Input.action_press(&"block")
	await wait_seconds(0.4)
	for side: String in ["lowerarm.l", "lowerarm.r"]:
		var arm := skeleton.get_bone_global_pose(skeleton.find_bone(side))
		assert_gt((arm * Vector3(0, 0.195, 0)).y, 0.68, side)


func test_the_scarf_hangs_down_when_he_stands() -> void:
	await wait_seconds(0.5)
	_hangs_well("standing")
	for tail in Scarf.REST.size():
		assert_lt(_scarf._spots[tail][5].y, _scarf._spots[tail][0].y - Scarf.LENGTHS[tail] * 0.6)


func test_the_scarf_comes_along_at_once_after_a_teleport() -> void:
	await wait_seconds(0.2)
	for spot: Vector3 in [Vector3(90, 0.05, -60), Vector3(91.0, 0.05, -60), Vector3(0, 0.05, 0)]:
		_player.global_position = spot
		_player.armature.rotation.y += 2.0
		await wait_process_frames(2)
		_hangs_well("teleport")


func test_the_scarf_comes_along_while_the_game_is_paused() -> void:
	await wait_seconds(0.2)
	get_tree().paused = true
	_player.global_position = Vector3(40, 0.05, 40)
	var frames := Engine.get_process_frames()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Engine.get_process_frames() > frames + 3, 2.0))
	_hangs_well("paused")


func test_the_scarf_drops_when_he_lies_down() -> void:
	_player.anim_tree.active = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.armature.rotation.x = -PI / 2.0
	_player.armature.position.y = 0.15
	await wait_seconds(0.8)
	_hangs_well("lying")
	for tail in Scarf.REST.size():
		var tip := _scarf.to_local(_scarf._spots[tail][5])
		assert_lt(-tip.z, 0.2, "lies on the back, does not stand up")


func test_the_scarf_stays_outside_the_back() -> void:
	for turn in 12:
		_player.global_position += Vector3(0.12, 0, 0).rotated(Vector3.UP, turn)
		_player.armature.rotation.y += 0.5
		await wait_process_frames(1)
		for tail in Scarf.REST.size():
			var joints: PackedVector3Array = (_scarf._tails[tail].material_override as ShaderMaterial).get_shader_parameter(&"joints")
			for joint in range(2, Scarf.JOINTS):
				var spot := joints[joint]
				var outside := _scarf._behind(spot, Vector3.ZERO) if tail == Scarf.WAIST else _scarf._outside(spot)
				assert_almost_eq(outside.distance_to(spot), 0.0, 0.03, "tail %d joint %d" % [tail, joint])


func test_the_scarf_ends_do_not_cut_through_each_other() -> void:
	Input.action_press(&"forward")
	Input.action_press(&"run")
	await wait_seconds(1.0)
	var bad := 0
	for step in 40:
		await wait_physics_frames(2)
		var back := _scarf.get_global_transform_interpolated().affine_inverse()
		var short_end := _scarf._side_view(back * _scarf._spots[1])
		for joint in range(3, Scarf.JOINTS):
			var spot := back * _scarf._spots[0][joint]
			if spot.distance_to(_scarf._over(spot, short_end, Scarf.LAYER)) > 0.013:
				bad += 1
	Input.action_release(&"run")
	assert_lt(bad, 12, "moments of 120 with the long end in the short one")


func _walks_smoothly(label: String) -> void:
	Engine.max_fps = 144
	Input.action_press(&"forward")
	await wait_seconds(1.0)
	assert_gt(_player.velocity.length(), 2.0, "%s: he walks" % label)
	var look := _scarf._tails[0].material_override as ShaderMaterial
	var between := 0
	var least := 1.0
	var most := 0.0
	var jolts := 0.0
	var last := Vector3.ZERO
	var speed := Vector3.ZERO
	var ticks := Engine.get_physics_frames()
	for frame in 100:
		await get_tree().process_frame
		if Engine.get_physics_frames() == ticks:
			between += 1
		ticks = Engine.get_physics_frames()
		var rush: float = look.get_shader_parameter(&"rush")
		least = minf(least, rush)
		most = maxf(most, rush)
		var tip: Vector3 = (look.get_shader_parameter(&"joints") as PackedVector3Array)[5]
		var now := (tip - last) / get_process_delta_time()
		if frame > 1:
			jolts += (now - speed).length()
		last = tip
		speed = now
	assert_gt(between, 20, "%s: frames without a physics step were tested" % label)
	assert_lt(most - least, 0.15, "%s: speed reaches the cloth evenly" % label)
	assert_lt(jolts / 98.0, 2.5, "%s: the tip does not jitter" % label)


func test_the_scarf_does_not_jitter_between_physics_steps() -> void:
	assert_true(get_tree().physics_interpolation)
	await _walks_smoothly("new camera")


func test_the_scarf_does_not_jitter_with_the_old_camera() -> void:
	_player.set_smooth_camera(false)
	assert_false(get_tree().physics_interpolation)
	await _walks_smoothly("old camera")


func test_the_scarf_flashes_with_the_body_and_stays_in_place() -> void:
	(_player.get_node(^"HitFlashComponent") as HitFlashComponent).flash()
	await wait_process_frames(2)
	for tail in _scarf._tails:
		assert_null(tail.material_overlay, "the plain mesh is never drawn over it")
	await wait_seconds(0.2)
	assert_lte(_scarf._flash_left, 0.0)


func test_hats_hide_the_leaf_mane_and_give_it_back() -> void:
	var leaves := _player.get_node(^"Armature/Skeleton3D/LeafHair/Model/leaf_hair") as MeshInstance3D
	assert_true(leaves.visible)
	for id: StringName in [&"samurai_helmet", &"rice_hat", &"frog_hat"]:
		_player.equipment.equip(Items.get_item(id) as EquipmentData)
		assert_false(leaves.visible, String(id))
		_player.equipment.unequip_all()
		assert_true(leaves.visible, "after %s" % id)
	_player.equipment.equip(Items.get_item(&"oni_mask") as EquipmentData)
	assert_true(leaves.visible, "a mask leaves the hair free")


func test_the_eyes_blink() -> void:
	var skin := (_player.get_node(^"Armature/Skeleton3D/Cube") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	assert_true(await wait_until(func() -> bool: return skin.get_shader_parameter(&"blink") > 0.4, 7.0))


func test_the_cloth_swings_and_does_not_crumple_in_a_dodge() -> void:
	await wait_seconds(0.3)
	_player.state_machine.change_state(&"Dodge")
	for i in 30:
		await wait_physics_frames(1)
		for tail in Scarf.REST.size():
			var spots := _scarf._spots[tail]
			for joint in range(2, Scarf.JOINTS):
				var bend := (spots[joint - 1] - spots[joint - 2]).angle_to(spots[joint] - spots[joint - 1])
				assert_lt(rad_to_deg(bend), 95.0, "tail %d joint %d" % [tail, joint])
