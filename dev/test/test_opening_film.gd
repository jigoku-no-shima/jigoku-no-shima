extends GutTest

const OPENING := preload("res://ui/opening/opening.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const MOMENTS: Array[float] = [0.0, 0.7, 3.4, 4.75, 8.4, 12.0, 15.6, 17.9, 21.8, 22.3, 24.0, 26.5, 29.4, 30.4, 30.5, 31.4, 33.0, 35.2, 37.4, 39.0, 39.6, 39.97]

var _game: Node
var _player: Player
var _opening: CanvasLayer


func before_all() -> void:
	get_tree().paused = false
	Save.play_opening = false
	_game = (load("res://game.tscn") as PackedScene).instantiate()
	var old := _game.get_node(^"Opening")
	_game.remove_child(old)
	old.free()
	add_child(_game)
	_player = get_tree().get_first_node_in_group(&"player") as Player


func after_each() -> void:
	Input.action_release(&"ui_accept")
	get_tree().paused = false
	Save.play_opening = false


func after_all() -> void:
	_game.free()


func _spawn() -> CanvasLayer:
	Save.play_opening = true
	_opening = OPENING.instantiate()
	_game.add_child(_opening)
	return _opening


func _gone() -> bool:
	return not is_instance_valid(_opening)


func _settle() -> void:
	for i in 20:
		await get_tree().physics_frame
	await get_tree().process_frame


func _warm(opening: CanvasLayer) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return opening._warming >= opening.FIRST_LOOKS.size(), 20.0)


func _state() -> Dictionary:
	var day_night := _player.get_node(^"../DayNight")
	var world := day_night.get_node(^"WorldEnvironment") as WorldEnvironment
	var sky := world.environment.sky.sky_material as ShaderMaterial
	var moves := _player.get_node(^"AnimationPlayer") as AnimationPlayer
	var layers := {}
	for node in _game.find_children("*", "CanvasLayer", true, false) + [Dialogue]:
		var layer := node as CanvasLayer
		layers[String(layer.name)] = layer.visible
	for hud in get_tree().get_nodes_in_group(&"hud"):
		for child in hud.get_children():
			if child is CanvasItem:
				layers["hud/" + child.name] = (child as CanvasItem).modulate
	var kept := _player.save_state()
	var npcs := {}
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		for mixer in node.find_children("*", "AnimationMixer", true, false):
			npcs[String(_game.get_path_to(mixer))] = mixer.process_mode
	return {
		"place": _player.global_position.snappedf(0.001),
		"facing": [_player.armature.rotation, _player.spring_arm_pivot.rotation, _player.spring_arm.rotation],
		"body": _player.armature.position,
		"state": _player.state_machine.current_state.name,
		"tree": _player.anim_tree.active,
		"clips": moves.get_animation_library_list(),
		"speed": moves.speed_scale,
		"camera": get_viewport().get_camera_3d() == _player.camera,
		"view": _player.camera.global_transform.origin.snappedf(0.001),
		"lens": [_player.camera.fov, _player.camera.h_offset],
		"phase": day_night.phase,
		"missions": Missions.save_state(),
		"gear": [kept["equipped"], kept["health"], kept["checkpoint"], kept["shrines"]],
		"music": get_tree().get_first_node_in_group(&"biome_music")._current,
		"air": world.environment.get_instance_id(),
		"light": [snappedf(world.environment.background_energy_multiplier, 0.01), snappedf(world.environment.ambient_light_energy, 0.01), snappedf(day_night.sun_light.light_energy, 0.01), Vector3(day_night.sun_light.light_color.r, day_night.sun_light.light_color.g, day_night.sun_light.light_color.b).snappedf(0.05)],
		"sky": [&"air_top", &"air_low", &"fill_top", &"fill_low"].map(func(part: StringName) -> Vector3: return sky.get_shader_parameter(part).snappedf(0.02)),
		"sun": [day_night.sky_anchor.visible, sky.get_shader_parameter(&"sun_way").distance_to(day_night.way_at(day_night._sun_turn(day_night.clock()))) < 0.01],
		"terrain": _player.get_node(^"../Terrain3D").process_mode,
		"npcs": npcs,
		"layers": layers,
		"paused": get_tree().paused,
		"flat": get_tree().root.disable_3d,
		"left": get_tree().get_nodes_in_group(&"cine_sky").size() + get_tree().get_nodes_in_group(&"cine_fire").size() + get_tree().root.find_children("*", "SubViewport", true, false).size(),
	}


func _same(before: Dictionary, after: Dictionary, moment: String) -> void:
	for key: String in before:
		assert_eq(str(after[key]), str(before[key]), "%s: %s" % [moment, key])


func test_movement_is_smoothed_before_control_returns() -> void:
	await _settle()
	var opening := _spawn()
	get_tree().physics_interpolation = false
	_player._camera_rig._starting = 2
	assert_true(await _warm(opening), "first looks drawn")
	assert_true(get_tree().paused, "world still waits")
	assert_true(get_tree().physics_interpolation)
	assert_eq(_player._camera_rig._starting, 0)
	opening.seek(39.7)
	assert_true(await Fixtures.wait_for(get_tree(), _gone, 4.0), "ends by itself")


func test_watching_and_skipping_end_in_the_same_state() -> void:
	await _settle()
	var plain := _state()
	assert_true(plain["camera"] and not plain["paused"], "the game runs by itself first")
	var opening := _spawn()
	assert_true(get_tree().paused, "world waits")
	assert_true(await _warm(opening), "first looks drawn")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(get_tree().root.disable_3d, "the map is not drawn behind the sea")
	opening.seek(31.0)
	opening.seek(39.7)
	assert_true(await Fixtures.wait_for(get_tree(), _gone, 4.0), "ends by itself")
	assert_false(get_tree().paused)
	await _settle()
	var watched := _state()
	_same(plain, watched, "watched")
	for moment in MOMENTS:
		opening = _spawn()
		opening.hold_seconds = 0.05
		await _warm(opening)
		opening.seek(moment)
		Input.action_press(&"ui_accept")
		var gone := await Fixtures.wait_for(get_tree(), _gone, 4.0)
		Input.action_release(&"ui_accept")
		assert_true(gone, "skip at %.2f ends" % moment)
		await _settle()
		_same(watched, _state(), "skip at %.2f" % moment)


func test_control_returns() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.seek(39.9)
	await Fixtures.wait_for(get_tree(), _gone, 4.0)
	await _settle()
	var from := _player.global_position
	Input.action_press(&"forward")
	for i in 40:
		await get_tree().physics_frame
	Input.action_release(&"forward")
	assert_gt(from.z - _player.global_position.z, 0.5, "he walks ahead")
	_player.global_position = from
	_player.armature.rotation.y = 0.0
	await _settle()


func test_he_walks_as_soon_as_he_stands() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.seek(opening.STANDS - 0.1)
	var from := _player.global_position
	Input.action_press(&"forward")
	var walks := await Fixtures.wait_for(get_tree(), func() -> bool: return _player.global_position.distance_to(from) > 0.2, 3.0)
	assert_true(walks and is_instance_valid(opening) and opening._clock < opening.LAST, "walks while the view still settles, at %.2f" % (opening._clock if is_instance_valid(opening) else 99.0))
	assert_false(get_tree().paused)
	var fastest := 0.0
	var last := get_viewport().get_camera_3d().global_position
	while not _gone():
		await get_tree().process_frame
		var now := get_viewport().get_camera_3d().global_position
		fastest = maxf(fastest, now.distance_to(last))
		last = now
	Input.action_release(&"forward")
	assert_lt(fastest, 0.6, "the view never jumps")
	assert_true(_player.camera.current)
	_player.global_position = from
	_player.armature.rotation.y = 0.0
	await _settle()


func test_the_handover_has_no_jump() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	opening.seek(39.99)
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_transform
	var lens := Vector2(camera.fov, camera.h_offset)
	var pose: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_global_pose(bone))
	opening._finish()
	var after := _player.camera
	await get_tree().process_frame
	await get_tree().physics_frame
	assert_true(get_viewport().get_camera_3d() == after)
	assert_lt(eye.origin.distance_to(after.global_position), 0.002, "camera stays")
	assert_lt(eye.basis.get_rotation_quaternion().angle_to(after.global_basis.get_rotation_quaternion()), 0.002, "view stays")
	assert_lt(lens.distance_to(Vector2(after.fov, after.h_offset)), 0.02, "lens stays")
	for bone in skeleton.get_bone_count():
		assert_lt(pose[bone].origin.distance_to(skeleton.get_bone_global_pose(bone).origin), 0.004, "bone %d stays" % bone)
	await _settle()


func _is_under(skeleton: Skeleton3D, bone: int, top: int) -> bool:
	while bone >= 0 and bone != top:
		bone = skeleton.get_bone_parent(bone)
	return bone == top


func _lowest(skeleton: Skeleton3D, bone_name: String, from: float) -> float:
	var ground: Object = _player.get_node(^"../Terrain3D").get(&"data")
	var cube := skeleton.get_node(^"Cube") as MeshInstance3D
	var top := skeleton.find_bone(bone_name)
	var lowest := INF
	for surface in cube.mesh.get_surface_count():
		var arrays := cube.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / verts.size()
		for i in verts.size() * each:
			var bind := bones[i]
			var bone := cube.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(cube.skin.get_bind_name(bind))
			if weights[i] < 0.95 or (bone != top and not (bone_name.begins_with("lowerarm") and _is_under(skeleton, bone, top))):
				continue
			var point := cube.skin.get_bind_pose(bind) * verts[i / each]
			if bone != top or point.y >= from:
				var spot := skeleton.global_transform * skeleton.get_bone_global_pose(bone) * point
				lowest = minf(lowest, spot.y - float(ground.get_surface_height(spot)))
	return lowest


func test_arms_and_feet_rest_on_the_sand() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	for t: float in [31.0, 32.5, 33.6, 34.2, 34.5, 34.8, 35.2, 36.0]:
		opening.seek(t)
		for side: String in ["l", "r"]:
			assert_between(_lowest(skeleton, "lowerarm." + side, 0.03), -0.025, 0.03 if t < 34.0 else 1.0, "arm %s at %.1f" % [side, t])
			if t > 34.9:
				assert_between(_lowest(skeleton, "foot." + side, 0.0), -0.025, 0.01, "foot %s at %.1f" % [side, t])
	for step in 91:
		opening.seek(34.5 + step * 0.02)
		for side: String in ["l", "r"]:
			assert_between(_lowest(skeleton, "lowerarm." + side, 0.12), -0.022, 0.0, "hand %s carries him at %.2f" % [side, 34.5 + step * 0.02])
	opening.seek(32.5)
	assert_lt(_lowest(skeleton, "head", 0.0), -0.04, "cheek in the sand")
	opening._finish()
	await _settle()


func test_he_wakes_with_closed_eyes_and_opens_them() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var skin := (_player.get_node(^"Armature/Skeleton3D/Cube") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	for look: Array in [[31.0, 0.99, 1.0], [32.5, 0.99, 1.0], [33.0, 0.3, 1.0], [33.7, 0.9, 1.0]]:
		opening.seek(look[0])
		await get_tree().process_frame
		await get_tree().process_frame
		assert_between(float(skin.get_shader_parameter(&"blink")), float(look[1]), float(look[2]), "at %.1f" % look[0])
	opening.seek(33.5)
	assert_eq(opening._dawn._face.shut, 0.0, "open")
	opening.seek(32.0)
	opening._finish()
	assert_eq(_player.get_node(^"Armature/Skeleton3D/LeafHair").shut, 0.0, "skipping leaves them open")
	await _settle()


func test_his_arms_never_spin_while_he_gets_up() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var before := {}
	for step in 280:
		opening.seek(30.6 + step / 30.0)
		for bone: String in ["lowerarm.l", "lowerarm.r"]:
			var now := skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
			if before.has(bone):
				assert_lt(rad_to_deg(now.angle_to(before[bone])), 30.0, "%s at %.2f" % [bone, 30.6 + step / 30.0])
			before[bone] = now
			var upper := skeleton.get_bone_global_pose(skeleton.get_bone_parent(skeleton.find_bone(bone))).basis.get_rotation_quaternion()
			var bent := upper.inverse() * now
			assert_lt(absf(rad_to_deg(wrapf(2.0 * atan2(bent.y, bent.w), -PI, PI))), 100.0, "%s wrung at %.2f" % [bone, 30.6 + step / 30.0])
	opening._finish()
	await _settle()


func test_his_feet_stay_in_the_picture_at_every_lens() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var before: float = opening._dawn._goal_lens
	for lens: float in [60.0, 75.0, 100.0]:
		opening._dawn._goal_lens = lens
		var lowest := INF
		for step in 25:
			opening.seek(36.0 + step * 0.1)
			var camera := get_viewport().get_camera_3d()
			var edge := tan(deg_to_rad(camera.fov * 0.5))
			for bone in skeleton.get_bone_count():
				var spot := camera.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin
				lowest = minf(lowest, spot.y / -spot.z / edge)
		assert_gt(lowest, -0.88, "lens %d" % lens)
	opening._dawn._goal_lens = before
	opening._finish()
	await _settle()


func test_the_sky_follows_the_brightness_of_the_sea() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var sky: Node = opening._film._sky
	var world: WorldEnvironment = sky._world
	var before := world.camera_attributes.exposure_multiplier
	for amount: float in [0.7, 1.0, 1.5]:
		world.camera_attributes.exposure_multiplier = amount
		for moment: float in [2.0, 19.0]:
			opening.seek(moment)
			assert_almost_eq(float(sky._look.get_shader_parameter(&"brightness")), amount, 0.0001, "%s" % moment)
		assert_almost_eq(opening._film.close_lens.exposure_multiplier, amount, 0.0001, "the rope shot's own lens")
		for moment: float in [24.0, 27.0]:
			opening.seek(moment)
			assert_almost_eq(float(opening._film._dome.get_shader_parameter(&"brightness")), amount, 0.0001, "%s" % moment)
	world.camera_attributes.exposure_multiplier = before
	opening._finish()
	await _settle()


func test_a_skip_leaves_no_wash_and_no_second_sun(at: float = use_parameters([12.0, 33.0])) -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	opening.seek(at)
	assert_true(opening._dawn._shore.visible)
	opening._restore()
	assert_false(opening._dawn._shore.visible)
	assert_false(opening._dawn._sun.visible)
	opening._finish()
	await _settle()


func test_every_second_can_be_shown_in_any_order() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var film: Node = opening._film
	opening.seek(26.9)
	var first := [film._camera.global_transform, film._man.global_transform, film._flames[2].global_position]
	for t: float in [18.0, 3.0, 29.9, 11.0, 23.0]:
		opening.seek(t)
	opening.seek(26.9)
	assert_eq(str([film._camera.global_transform, film._man.global_transform, film._flames[2].global_position]), str(first))
	opening._finish()
	await _settle()


func test_the_flames_move_without_a_jerk() -> void:
	var film: Node = add_child_autofree((load("res://cine/opening/film.tscn") as PackedScene).instantiate())
	for index in film._flames.size():
		var last := Vector3.ZERO
		var pace := Vector3.ZERO
		for step in int((film.GONE - film.LOWER - 1.0) * 60.0):
			var t: float = film.LOWER + 1.0 + step / 60.0
			var place: Vector3 = film._flame_at(t, index)
			var now := (place - last) * 60.0
			if step > 1:
				assert_true(rad_to_deg(pace.angle_to(now)) < 8.0 or pace.length() < 1.0, "flame %d turns at %.2f" % [index, t])
				assert_lt((now - pace).length(), 0.5, "flame %d speed at %.2f" % [index, t])
			pace = now
			last = place


func test_the_flames_never_go_through_him() -> void:
	var film := (load("res://cine/opening/film.tscn") as PackedScene).instantiate()
	add_child(film)
	var skeleton := film.get_node(^"Man/Armature/Skeleton3D") as Skeleton3D
	for step in 60:
		var t := 27.4 + step * 0.05
		film.seek(t)
		await get_tree().process_frame
		for bone: String in ["head", "body", "hand.l", "hand.r", "foot.l", "foot.r"]:
			var spot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
			for index in film._flames.size():
				for age in 10:
					assert_gt(spot.distance_to(film._flame_at(t - age * 0.05, index)), 0.14, "flame %d and %s at %.2f" % [index, bone, t])
	film.free()


func test_the_face_stays_out_of_the_first_shot() -> void:
	var opening := _spawn()
	await _warm(opening)
	opening.set_process(false)
	var film: Node = opening._film
	var skeleton := film.get_node(^"Man/Armature/Skeleton3D") as Skeleton3D
	var head := skeleton.find_bone("head")
	for step in 44:
		opening.seek(step * 0.1)
		var camera: Camera3D = film._camera
		var spot := camera.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(head)).origin
		var top := tan(deg_to_rad(camera.fov * 0.5)) * -spot.z
		assert_gt(spot.y, top * 0.8, "neck near or over the top edge at %.1f" % (step * 0.1))
	opening._finish()
	await _settle()


func test_freed_in_the_middle_leaves_the_game_visible() -> void:
	await _settle()
	var plain := _state()
	for moment: float in [6.0, 36.0]:
		var opening := _spawn()
		await _warm(opening)
		opening.seek(moment)
		opening.free()
		get_tree().paused = false
		await _settle()
		_same(plain, _state(), "freed at %.1f" % moment)


func test_without_new_game_nothing_is_loaded_or_shown() -> void:
	Save.play_opening = false
	var opening := OPENING.instantiate() as CanvasLayer
	_game.add_child(opening)
	assert_true(opening.is_queued_for_deletion(), "no opening on continue or load")
	assert_null(opening._film, "no film made")
	assert_null(opening._dawn, "no beach shot made")
	assert_false(get_tree().paused)
	await get_tree().process_frame


func test_the_sound_starts_with_the_picture_and_stays_with_it() -> void:
	var opening := _spawn()
	var sounds: AudioStreamPlayer = opening.get_node(^"Sounds")
	assert_false(sounds.playing, "silent while the first looks are drawn")
	assert_gt(sounds.stream.get_length(), opening.LAST - 0.1, "long enough")
	await _warm(opening)
	assert_lt(sounds.get_playback_position(), 0.3, "starts at its beginning")
	var apart := func() -> float: return absf(sounds.get_playback_position() - AudioServer.get_output_latency() - opening._clock)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return opening._clock > 1.0, 5.0))
	assert_lt(apart.call(), 0.15, "together after a second")
	for slip: float in [-0.7, 0.7]:
		opening._clock += slip
		var kept: float = opening._clock
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		assert_almost_eq(opening._clock, kept, 0.6, "the picture does not jump")
		assert_lt(apart.call(), 0.15, "together again after %.1f" % slip)
	opening._finish()
	await _settle()


func test_his_hands_stay_on_the_rope_and_the_mast_and_his_feet_on_the_deck() -> void:
	var film: Node = add_child_autofree((load("res://cine/opening/film.tscn") as PackedScene).instantiate())
	var skeleton: Skeleton3D = film.get_node(^"Man/Armature/Skeleton3D")
	var worst := {"hand": 0.0, "foot": 0.0, "hips": 0.0}
	var feet := {}
	var hips := Vector3.ZERO
	for step in int(film.HIT * 30.0):
		var t := step / 30.0
		film.seek(t)
		for side: String in ["l", "r"]:
			var fist := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm." + side)) * Vector3(0.0, film.HeroPose.FIST, 0.0)
			worst["hand"] = maxf(worst["hand"], fist.distance_to(film._hero._handles[side].position))
		if t < film.STORM or t > film.CLOSING:
			feet.clear()
			continue
		var now := skeleton.get_bone_global_pose(skeleton.find_bone("body")).origin
		for side: String in ["l", "r"]:
			var foot := skeleton.get_bone_global_pose(skeleton.find_bone("foot." + side)).origin
			if feet.has(side) and [film.ROCK, film.CLOSING].all(func(cut: float) -> bool: return absf(t - cut) > 0.04):
				worst["foot"] = maxf(worst["foot"], foot.distance_to(feet[side]))
				worst["hips"] = maxf(worst["hips"], now.distance_to(hips) * 30.0)
			feet[side] = foot
		hips = now
	assert_lt(worst["hand"], 0.01, "a hand leaves what it holds")
	assert_lt(worst["foot"], 0.005, "a planted foot slides")
	assert_lt(worst["hips"], 1.6, "he is thrown about too fast")
