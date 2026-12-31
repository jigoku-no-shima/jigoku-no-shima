extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const ACTIONS: Array[StringName] = [&"forward", &"back", &"run", &"jump", &"dodge", &"block"]

var _root: Node3D
var _player: Player
var _skeleton: Skeleton3D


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
	_skeleton = _player.get_node(^"Armature/Skeleton3D")
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")
	await wait_seconds(0.2)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	Settings.set_hold_run(false)


func _amount(node: String) -> float:
	return _player.anim_tree.get("parameters/%s/blend_amount" % node)


func _toe(side: String) -> Vector3:
	var bone := _skeleton.find_bone("foot." + side)
	var rest := _skeleton.get_bone_global_rest(bone)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(bone) * (rest.affine_inverse() * Vector3(rest.origin.x, 0.0, rest.origin.z + 0.055))


func test_every_clip_the_moves_ask_for_is_there() -> void:
	var clips := _player.anim_player()
	for clip: String in ["dodge_f", "dodge_b", "dodge_l", "dodge_r", "land", "land_hard", "land_run", "land_jog", "stop", "turn", "guard_hit", "guard_fists", "look_around", "shoulders", "carry", "block_shield"]:
		assert_true(clips.has_animation("moves/" + clip), clip)
	var tree := _player.anim_tree.tree_root as AnimationNodeBlendTree
	for space: StringName in [&"Move", &"Air"]:
		var points := tree.get_node(space) as AnimationNodeBlendSpace2D
		assert_gt(points.get_blend_point_count(), 7)
		for i in points.get_blend_point_count():
			assert_true(clips.has_animation((points.get_blend_point_node(i) as AnimationNodeAnimation).animation))


func test_a_running_foot_on_the_ground_stays_where_it_is() -> void:
	Settings.set_hold_run(true)
	_player.stats.set_current(100.0, 9999.0)
	Input.action_press(&"forward")
	Input.action_press(&"run")
	await wait_seconds(1.0)
	var slowest := INF
	var phase := _player.moves._phase
	var last := _toe("l") - _player.global_position
	for i in 60:
		await wait_process_frames(1)
		var now := _toe("l") - _player.global_position
		var walked := fposmod(_player.moves._phase - phase, 1.0) * PlayerMoves.STRIDES[2]
		phase = _player.moves._phase
		if walked > 0.02 and now.y < 0.02 and last.y < 0.02:
			slowest = minf(slowest, absf(now.z - last.z - walked) / walked)
		last = now
	assert_lt(slowest, 0.15, "the planted foot rests while he runs over it")


func test_he_stands_level_again_after_everything() -> void:
	Input.action_press(&"forward")
	await wait_seconds(0.3)
	_player.state_machine.change_state(&"Jump")
	await wait_seconds(0.2)
	assert_gt(_amount("Fly"), 0.8)
	Input.action_release(&"forward")
	await wait_seconds(2.0)
	assert_lt(_amount("Fly"), 0.01)
	assert_eq(_amount("Act"), 0.0)
	assert_lt(_amount("Go"), 0.02)
	assert_almost_eq(_skeleton.transform.basis.y.angle_to(Vector3.UP), 0.0, 0.01)


func test_the_arms_hang_still_while_he_stands(library: String = use_parameters(["moves", "moves_armor", "moves_katana", "moves_torch"])) -> void:
	var clip := _player.anim_player().get_animation(library + "/idle")
	for bone: String in ["upperarm.l", "lowerarm.l", "upperarm.r", "lowerarm.r"]:
		var track := clip.find_track(NodePath("Armature/Skeleton3D:" + bone), Animation.TYPE_ROTATION_3D)
		var last := 0.0
		var jerk := 0.0
		for key in range(1, clip.track_get_key_count(track)):
			var turn := (clip.track_get_key_value(track, key) as Quaternion).inverse() * (clip.track_get_key_value(track, key - 1) as Quaternion)
			var speed := rad_to_deg(2.0 * Vector3(turn.x, turn.y, turn.z).length()) / (clip.track_get_key_time(track, key) - clip.track_get_key_time(track, key - 1))
			if key > 1:
				jerk = maxf(jerk, absf(speed - last))
			last = speed
		assert_lt(jerk, 1.5, "%s %s: degrees a second from one key to the next" % [library, bone])


func test_a_dodge_picks_the_clip_of_its_direction() -> void:
	for pair: Array in [[Vector3.FORWARD, &"moves/dodge_f"], [Vector3.BACK, &"moves/dodge_b"], [Vector3.RIGHT, &"moves/dodge_r"], [Vector3.LEFT, &"moves/dodge_l"]]:
		_player.armature.rotation.y = 0.0
		_player.moves.dodge(pair[0])
		assert_eq(_player.moves._act, pair[1])


func test_moving_ends_a_landing_at_once() -> void:
	_player.moves.play(&"moves/land_hard", 0.0)
	await wait_physics_frames(2)
	Input.action_press(&"forward")
	await wait_seconds(0.2)
	assert_eq(_player.moves._act, &"")
	assert_lt(_amount("Act"), 0.05)
	assert_gt(Vector2(_player.velocity.x, _player.velocity.z).length(), 2.0)


func test_a_blocking_blade_stays_out_of_the_shield() -> void:
	for weapon: StringName in [&"sword", &"tanto", &"destiny_sword"]:
		for shield: StringName in [&"shield", &"iron_shield"]:
			_player.equipment.equip(Items.get_item(weapon))
			_player.equipment.equip(Items.get_item(shield))
			_player.set_blocking(true)
			await wait_seconds(0.5)
			var blade := _player.equipment.weapon_model()
			var tip := (blade.get_node(^"Tip") as Node3D).position
			var plate := _player.equipment.left_hand.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var nearest := INF
			for i in 21:
				var spot := plate.global_transform.affine_inverse() * (blade.global_transform * (tip * (i / 20.0)))
				nearest = minf(nearest, spot.distance_to(spot.clamp(plate.get_aabb().position, plate.get_aabb().end)))
			assert_gt(nearest, 0.03, "%s and %s" % [weapon, shield])
			_player.set_blocking(false)
			await wait_seconds(0.3)


func test_both_fists_close_round_a_two_handed_handle() -> void:
	for weapon: StringName in [&"oni_club", &"axe", &"naginata", &"wooden_mallet"]:
		_player.equipment.equip(Items.get_item(weapon))
		for blocking: bool in [false, true]:
			_player.set_blocking(blocking)
			await wait_seconds(0.5)
			var grip := _player.equipment.weapon_grip.global_transform
			for side: String in ["l", "r"]:
				var arm := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("lowerarm." + side))
				var hole := arm.basis.z.normalized()
				assert_gt(absf(hole.dot(grip.basis.y.normalized())), 0.85, "%s %s blocking %s" % [weapon, side, blocking])
				var fist := grip.affine_inverse() * (arm * Vector3(0.0, 0.195, 0.0))
				assert_lt(Vector2(fist.x, fist.z).length(), 0.01, "%s %s on the handle" % [weapon, side])
		_player.set_blocking(false)


func _hand_from_middle() -> float:
	var arm := _skeleton.get_bone_global_pose(_skeleton.find_bone("lowerarm.l")) * Vector3(0.0, 0.195, 0.0)
	return absf(arm.x)


func test_arms_make_room_only_while_something_thick_is_worn() -> void:
	await wait_seconds(0.3)
	var idle := (_player.anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Idle") as AnimationNodeAnimation
	assert_eq(idle.animation, &"moves/idle")
	var bare := _hand_from_middle()
	_player.equipment.equip(Items.get_item(&"samurai_armor"))
	await wait_seconds(0.3)
	assert_eq(idle.animation, &"moves_armor/idle")
	assert_gt(_hand_from_middle(), bare + 0.01)
	_player.moves.play(&"moves/land", 0.0)
	assert_eq(_player.moves._act, &"moves/land")
	_player.equipment.equip(Items.get_item(&"torch"))
	assert_eq(idle.animation, &"moves_torch/idle")
	_player.equipment.equip(Items.get_item(&"katana"))
	assert_eq(idle.animation, &"moves_katana/idle")
	_player.equipment.unequip_all()
	assert_eq(idle.animation, &"moves/idle")


func test_shoulders_are_back_in_place_after_a_swing() -> void:
	_player.equipment.equip(Items.get_item(&"axe"))
	await wait_seconds(0.5)
	var bone := _skeleton.find_bone("upperarm.l")
	var moved := 0.0
	_player.state_machine.change_state(&"Attack")
	for i in 40:
		await wait_process_frames(1)
		moved = maxf(moved, _skeleton.get_bone_pose_position(bone).distance_to(_skeleton.get_bone_rest(bone).origin))
	await wait_seconds(1.5)
	assert_lt(moved, 0.04)
	assert_almost_eq(_skeleton.get_bone_pose_position(bone).distance_to(_skeleton.get_bone_rest(bone).origin), 0.0, 0.002)


func test_a_fallen_hero_leaves_no_weapon_in_the_air(held: StringName = use_parameters([&"axe", &"tanto"])) -> void:
	Inventory.add(held, 1)
	_player.equip(held)
	await wait_seconds(0.5)
	var model := _player.equipment.weapon_grip.get_child(0) as Node3D
	var before := model.transform
	_player.stats.take_damage(99999.0)
	assert_true(await wait_until(func() -> bool: return model.top_level, 5.0), "it leaves his hand")
	await wait_seconds(1.2)
	assert_lt(absf(model.global_position.y), 0.12, "on the ground")
	assert_lt(absf(model.global_basis.y.normalized().y), 0.05, "flat")
	_player.respawn()
	_player.state_machine.change_state(&"Idle")
	await wait_seconds(0.4)
	assert_almost_eq(model.global_basis.get_scale().x, 1.0, 0.05, "full size")
	assert_true(model.top_level, "beside him while he lies")
	assert_lt(absf(model.global_position.y), 0.12)
	assert_true(await wait_until(func() -> bool: return not model.top_level, 4.0), "taken up again")
	assert_true(model.transform.is_equal_approx(before), "back in his hand")


func test_a_bump_that_stops_him_does_not_jerk_his_arms() -> void:
	var moves := _player.moves
	moves.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 60:
		moves._walk(&"Run", 7.5, Vector2(0.0, 7.5), 1.0 / 60.0)
	var go := moves._go
	var spot := moves._spot
	moves._walk(&"Fall", 0.0, Vector2.ZERO, 1.0 / 60.0)
	assert_lt(go - moves._go, 0.05)
	assert_lt(spot.distance_to(moves._spot), 0.3)
	for i in 20:
		moves._walk(&"Idle", 0.0, Vector2.ZERO, 1.0 / 60.0)
	assert_lt(moves._go, 0.05, "and still comes to rest")
