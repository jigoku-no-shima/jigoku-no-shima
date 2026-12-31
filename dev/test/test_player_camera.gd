extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const RIG := preload("res://characters/player/camera_rig.gd")

var _player: Player


func before_each() -> void:
	super.before_each()
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")
	await wait_physics_frames(2)


func after_each() -> void:
	get_tree().paused = false
	for action: StringName in [&"forward", &"run", &"left", &"right"]:
		Input.action_release(action)


func _eye() -> Vector3:
	return _player.camera.global_position


func _focus() -> Vector3:
	return _player.spring_arm.global_position


func _reach() -> float:
	return _eye().distance_to(_focus())


func _frozen_share(seconds: float) -> float:
	var still := 0
	var frames := 0
	var last := _eye()
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		OS.delay_msec(3)
		frames += 1
		still += int(_eye().distance_to(last) < 0.00001)
		last = _eye()
	assert_gt(frames, int(seconds * 90.0), "more frames than physics steps")
	return float(still) / frames


func test_the_camera_moves_on_every_drawn_frame() -> void:
	Input.action_press(&"forward")
	await wait_seconds(0.5)
	assert_lt(await _frozen_share(0.6), 0.1)
	_player.smooth_camera = false
	assert_gt(await _frozen_share(0.6), 0.25, "the old one waits for physics steps")


func test_the_visible_body_moves_with_the_camera() -> void:
	Input.action_press(&"forward")
	Input.action_press(&"run")
	await wait_seconds(0.8)
	var drawn := _player.armature.get_global_transform_interpolated().origin.z
	for i in 40:
		await get_tree().process_frame
		if i > 0:
			assert_almost_eq(_focus().z, drawn, 0.002)
		drawn = _player.armature.get_global_transform_interpolated().origin.z
		OS.delay_msec(2)


func test_only_moving_bodies_are_interpolated() -> void:
	assert_true(get_tree().physics_interpolation)
	assert_false(get_tree().root.is_physics_interpolated())
	assert_true(_player.armature.is_physics_interpolated())
	assert_false(_player.camera.is_physics_interpolated())
	assert_false(_root.is_physics_interpolated())
	var enemy := await _spawn(MEZU, PARKED)
	assert_true(enemy.is_physics_interpolated())


func test_a_look_is_not_delayed() -> void:
	var before := -_player.camera.global_basis.z
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100, 0)
	_player._unhandled_input(motion)
	assert_almost_eq(before.angle_to(-_player.camera.global_basis.z), 100 * Player.MOUSE_SENSITIVITY * Settings.get_look_speed("mouse"), 0.01)


func test_looking_up_stays_above_the_ground_and_near_the_hero() -> void:
	var top := Player.LOOK_UP_LIMIT
	var last := _eye()
	for i in 90:
		_player._turn_camera(0.0, 0.02)
		_player._camera_rig.follow(1.0 / 60.0)
		assert_gt(_eye().y, 0.4)
		assert_lt(_eye().distance_to(last), 0.12, "glides")
		last = _eye()
	assert_almost_eq(_player.spring_arm.rotation.x, top, 0.001)
	assert_between(_reach(), 1.1, 1.5)
	var crown := _player.camera.unproject_position(_player.global_position + Vector3.UP * 1.1)
	assert_between(crown.y / _player.get_viewport().get_visible_rect().size.y, 0.6, 1.0, "his head low in the picture")
	for i in 100:
		_player._turn_camera(0.0, -0.02)
		_player._camera_rig.follow(1.0 / 60.0)
		assert_lt(_eye().distance_to(last), 0.12, "glides back")
		last = _eye()
	assert_almost_eq(_player.spring_arm.rotation.x, -Player.PITCH_LIMIT, 0.001)


func test_looking_up_with_rising_ground_behind() -> void:
	var hill := _add_box(Vector3(0, -0.5, 4.4), Vector3(12, 1, 8))
	hill.rotation.x = -deg_to_rad(18.0)
	hill.position = Vector3(0, 0, 0.6) + hill.basis * Vector3(0, -0.5, 4)
	await wait_physics_frames(2)
	for i in 60:
		_player._turn_camera(0.0, 0.03)
		await get_tree().process_frame
	await wait_seconds(0.6)
	var ground := maxf((_eye().z - 0.6) * tan(deg_to_rad(18.0)), 0.0)
	assert_gt(_eye().y - ground, 0.35)
	assert_gt(_reach(), 1.0)


func test_a_saved_look_up_comes_back() -> void:
	_player._turn_camera(0.0, 1.5)
	var facing: Array = _player.save_state()["facing"]
	_player._turn_camera(0.0, -1.5)
	_player.load_state({"facing": facing})
	assert_almost_eq(_player.spring_arm.rotation.x, Player.LOOK_UP_LIMIT, 0.001)


func test_a_step_up_is_soft_and_never_far_behind() -> void:
	var from := _focus().y
	_add_box(Vector3(0, -0.4, 0), Vector3(6, 1.0, 6))
	_player.global_position.y += 0.1
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_lt(_focus().y - from, 0.06, "not in one frame")
	await wait_seconds(0.4)
	assert_almost_eq(_focus().y - _player.global_position.y, _player.spring_arm.position.y, 0.01)
	_player.velocity.y = 8.0
	for i in 60:
		await get_tree().process_frame
		OS.delay_msec(4)
		assert_lt(absf(_focus().y - _player.spring_arm.position.y - _player.global_position.y), RIG.RISE_LAG + 0.25)


func test_a_thick_wall_behind_never_holds_the_camera() -> void:
	await wait_seconds(0.3)
	assert_almost_eq(_reach(), 3.0, 0.1)
	_add_box(Vector3(0, 1.5, 4), Vector3(8, 3, 5))
	await wait_physics_frames(1)
	for i in 30:
		await get_tree().process_frame
		assert_lt(_eye().z, 1.5)


func test_a_thin_post_is_passed_in_a_moment_and_never_from_inside() -> void:
	await wait_seconds(0.3)
	_player.set_process(false)
	_add_box(Vector3(0, 1.5, 1.2), Vector3(0.3, 3, 0.3))
	await wait_physics_frames(1)
	var sizes: Array[float] = []
	for i in 40:
		_player._camera_rig.follow(0.01)
		sizes.append(_eye().z)
		assert_false(_eye().z > 1.05 and _eye().z < 1.35, "inside at %.2f" % _eye().z)
	assert_gt(sizes[0], 1.35, "slides, does not jump")
	assert_lt(sizes[-1], 1.05, "in front at last")


func test_the_body_hides_only_while_the_camera_is_in_the_head() -> void:
	var skin := _player.get_node(^"Armature/Skeleton3D/Cube") as MeshInstance3D
	var walls: Array[Node] = [_add_box(Vector3(0, 1.5, 0.9), Vector3(8, 3, 1)), _add_box(Vector3(0.9, 1.5, 0), Vector3(1, 3, 8))]
	await wait_seconds(0.3)
	assert_eq(skin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for wall in walls:
		wall.free()
	await wait_seconds(0.8)
	assert_eq(skin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func _add_veil_wall(z: float) -> void:
	var wall := _add_box(Vector3(0, 1.5, z), Vector3(12, 4, 0.6))
	wall.add_to_group(Player.CAMERA_IGNORE)
	wall.collision_layer |= RIG.VEIL_LAYER
	await wait_physics_frames(1)


func test_the_camera_never_rests_inside_a_see_through_wall() -> void:
	_player.set_process(false)
	await _add_veil_wall(3.0)
	for i in 60:
		_player._camera_rig.follow(1.0 / 60.0)
	assert_between(_eye().z, 1.6, 2.6, "in front while there is room")
	_player.global_position.z = 1.9
	await wait_physics_frames(1)
	for i in 60:
		_player._camera_rig.follow(1.0 / 60.0)
	assert_gt(_eye().z, 3.4, "right through with his back to it")


func test_the_lens_keeps_off_a_wall_beside_it() -> void:
	_player.set_process(false)
	for i in 60:
		_player._camera_rig.follow(1.0 / 60.0)
	assert_eq(_player._camera_rig._push, Vector3.ZERO, "nothing in the open")
	var free := _eye() + _player.camera.global_basis.x * _player.camera.h_offset
	_add_box(Vector3(free.x + 0.3 + 0.5, 1.5, free.z), Vector3(1, 4, 1))
	await wait_physics_frames(1)
	var last := free
	for i in 60:
		_player._camera_rig.follow(1.0 / 60.0)
		var lens := _eye() + _player.camera.global_basis.x * _player.camera.h_offset
		assert_lt(lens.distance_to(last), 0.06, "glides")
		last = lens
	assert_between(free.x + 0.3 - last.x, 0.45, 0.6)


func test_a_boss_beside_the_lens_never_moves_it() -> void:
	await wait_seconds(0.3)
	var before := _player.camera.position
	var mezu := await _spawn(MEZU, Vector3(0, 0.05, 2.0))
	mezu.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(3)
	await wait_process_frames(3)
	assert_eq(_player._camera_rig._push, Vector3.ZERO)
	assert_almost_eq(_player.camera.position, before, Vector3.ONE * 0.01)


func test_the_camera_jumps_with_a_teleport() -> void:
	_player.global_position += Vector3(20, 3, 0)
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_lt(_focus().distance_to(_player.global_position + Vector3.UP * _player.spring_arm.position.y), 0.2)
	assert_lt(_player.armature.get_global_transform_interpolated().origin.distance_to(_player.global_position), 0.2)


func test_a_boss_fight_eases_the_camera_back_and_in_again() -> void:
	var arena := Area3D.new()
	var ring := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 14.0
	cylinder.height = 12.0
	ring.shape = cylinder
	arena.add_child(ring)
	_root.add_child(arena)
	var mezu: Boss = MEZU.instantiate()
	mezu.arena = arena
	mezu.position = Vector3(0, 0.05, -8)
	_root.add_child(mezu)
	assert_true(await wait_until(func() -> bool: return _player._camera_rig._boss_near, 3.0), "fight on")
	assert_lt(_reach(), 3.4, "not at once")
	mezu.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_seconds(2.6)
	assert_almost_eq(_reach(), 3.0 + RIG.BOSS_BACK, 0.05)
	mezu.free()
	await wait_seconds(2.6)
	assert_almost_eq(_reach(), 3.0, 0.05)


func test_the_old_camera_comes_back_whole() -> void:
	_player._turn_camera(0.0, 1.5)
	_player.smooth_camera = false
	assert_false(get_tree().physics_interpolation)
	assert_false(_player.spring_arm_pivot.top_level)
	assert_eq(_player.spring_arm_pivot.position, Vector3.ZERO)
	assert_almost_eq(_player.spring_arm.rotation.x, Player.PITCH_LIMIT, 0.001)
	_player._turn_camera(0.0, -Player.PITCH_LIMIT)
	await wait_seconds(1.0)
	assert_almost_eq(_eye().distance_to(_focus()), 3.0, 0.1)
	_player.smooth_camera = true
	await wait_seconds(0.2)
	assert_almost_eq(_reach(), 3.0, 0.1)


func test_he_shows_again_after_his_weapon_is_gone_while_the_camera_is_in_his_head() -> void:
	_player.equip(&"sword")
	var body: Array[Node] = _player.armature.find_children("*", "GeometryInstance3D", true, false)
	var before := body.map(func(part: GeometryInstance3D) -> int: return part.cast_shadow)
	_player._camera_rig._hide_body()
	_player.unequip()
	await wait_process_frames(2)
	_player._camera_rig.show_body()
	for i in body.size():
		if is_instance_valid(body[i]):
			assert_eq(body[i].cast_shadow, before[i], body[i].name)
	assert_eq(_player._camera_rig._hidden.size(), 0)
