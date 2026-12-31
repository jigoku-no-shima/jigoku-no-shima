extends GutTest

const SCENE := preload("res://intro/intro.tscn")
const SCRIPT := preload("res://intro/intro.gd")


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_each() -> void:
	SCRIPT._played_once = false


func _open(run := false) -> Node3D:
	SCRIPT._played_once = false
	var intro: Node3D = add_child_autofree(SCENE.instantiate())
	if not run:
		intro.set_process(false)
		intro._add_menu()
		intro._warm = SCRIPT.WARM_FRAMES
	return intro


func _state(intro: Node3D) -> Dictionary:
	var camera: Camera3D = intro.get_node("Camera3D")
	var state := {
		"time": intro._now,
		"camera": camera.global_transform,
		"fov": camera.fov,
		"haze": intro.get_node("NightSky").haze_to,
		"flash": intro.get_node("NightSky")._flash,
		"bolt": intro.get_node("NightSky")._bolt.visible,
		"sea": intro.get_node("StormSea")._time,
		"glow": intro.get_node("FarIsland/Summit").glow,
		"crater": intro.get_node("CraterLight").light_energy,
		"flame": intro.get_node("BlueFlame").strength,
		"body": intro.get_node("BlueFlame").body,
		"sparks": intro.get_node("BlueFlame")._sparks.visible,
		"fog": intro.get_node("Fog").visible,
		"burning": intro.get_node("UI/Title").visible,
		"music": intro.get_node("Music").playing,
		"menu": intro._menu.visible,
		"awake": intro._menu.can_process(),
		"song": intro._menu.get_node("MenuMusic").playing,
	}
	for index in 5:
		state["gate%d" % index] = intro.get_node("FarIsland/Shrine%d" % (index + 1)).lit
	var fade: ShaderMaterial = intro.get_node("UI/Fade").material
	state["dark"] = fade.get_shader_parameter(&"dark")
	state["open"] = fade.get_shader_parameter(&"open")
	if state["menu"]:
		state["title"] = intro._menu.get_node("Main/Column/Title").modulate.a
		state["buttons"] = intro._menu.get_node("Main").modulate.a
		state["loud"] = intro._menu.get_node("MenuMusic").volume_db
		var blur: ShaderMaterial = intro._menu.get_node("Blur").material
		for key: String in ["blur", "brightness", "saturation"]:
			state[key] = blur.get_shader_parameter(key)
	return state


func _key(code: Key, echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	return event


func _end_state() -> Dictionary:
	var intro := _open()
	intro.seek(intro.end_at)
	intro._set_dark(0.0)
	var state := _state(intro)
	intro.free()
	return state


func test_a_skip_at_any_second_ends_the_same() -> void:
	var end := _end_state()
	assert_true(end["menu"], "the menu is up")
	assert_eq(end["title"], 1.0, "the menu's own title shows")
	assert_eq(end["buttons"], 1.0)
	assert_eq(end["loud"], 0.0)
	assert_eq(end["blur"], 2.5, "the blur of the start menu's own file")
	assert_false(end["music"], "the first track stopped")
	assert_false(end["burning"], "the painted title is gone")
	for second in 13:
		var intro := _open()
		for step in second * 4 + 1:
			intro.seek(step * 0.25)
		get_viewport().push_input(_key(KEY_A + second))
		assert_true(intro._skipping, "second %d: skipped" % second)
		assert_true(get_viewport().is_input_handled(), "second %d: the press is used up" % second)
		await wait_seconds(SCRIPT.FADE_OUT + SCRIPT.FADE_IN + 0.15)
		assert_eq_deep(_state(intro), end)
		intro.free()
		await wait_process_frames(1)


func test_playing_to_the_end_lands_where_a_skip_does() -> void:
	var end := _end_state()
	var intro := _open()
	var t := 0.0
	while t < intro.end_at:
		intro.seek(t)
		t += 1.0 / 30.0
	intro.seek(intro.end_at)
	intro._set_dark(0.0)
	assert_eq_deep(_state(intro), end)


func test_a_later_visit_starts_at_the_end() -> void:
	var end := _end_state()
	SCRIPT._played_once = true
	var intro: Node3D = add_child_autofree(SCENE.instantiate())
	intro.set_process(false)
	intro._set_dark(0.0)
	assert_eq_deep(_state(intro), end)


func test_plays_only_once_per_launch() -> void:
	var first := _open()
	assert_eq(first._now, 0.0)
	assert_false(first._menu.visible)
	var second: Node3D = add_child_autofree(SCENE.instantiate())
	assert_eq(second._now, second.end_at)
	assert_true(second._menu.visible)


func test_the_island_loads_ahead_only_as_the_real_title() -> void:
	_open()
	assert_eq(ResourceLoader.load_threaded_get_status(Save.GAME_SCENE), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "not inside another scene")
	var before := get_tree().current_scene
	for later: bool in [false, true]:
		SCRIPT._played_once = later
		get_tree().change_scene_to_packed(SCENE)
		await get_tree().scene_changed
		var asked := func() -> bool: return ResourceLoader.load_threaded_get_status(Save.GAME_SCENE) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		assert_true(await wait_until(asked, 5.0), "later visit: %s" % later)
		assert_not_null(ResourceLoader.load_threaded_get(Save.GAME_SCENE))
		get_tree().unload_current_scene()
		await wait_process_frames(2)
	assert_null(before, "no scene of the test runner was lost")


func test_the_shader_list_matches_the_island() -> void:
	var seen := {}
	_walk(Save.GAME_SCENE, seen)
	var found := seen.keys().filter(func(path: String) -> bool: return path.get_extension() == "gdshader")
	found.sort()
	assert_gt(found.size(), 50)
	assert_eq(found, Array(SCRIPT.IslandShaders.PATHS), "a shader missing here makes the title film stutter")


func _walk(path: String, seen: Dictionary) -> void:
	for need in ResourceLoader.get_dependencies(path):
		var parts := need.split("::")
		var file := parts[-1]
		if parts[0].begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(parts[0])):
			file = ResourceUID.get_id_path(ResourceUID.text_to_id(parts[0]))
		if not seen.has(file):
			seen[file] = true
			_walk(file, seen)


func test_only_real_presses_skip() -> void:
	var intro := _open()
	intro.seek(3.0)
	get_viewport().push_input(InputEventMouseMotion.new())
	get_viewport().push_input(_key(KEY_X, true))
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 1.0
	get_viewport().push_input(stick)
	assert_false(intro._skipping, "a mouse move, a held key or a stick does not skip")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_viewport().push_input(click)
	assert_true(intro._skipping, "a click does")


func test_a_pad_button_skips() -> void:
	var intro := _open()
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	get_viewport().push_input(button)
	assert_true(intro._skipping)


func test_the_same_second_always_looks_the_same() -> void:
	var intro := _open()
	for t: float in [1.4, 4.2, 7.5, 9.7, 11.0, 12.3]:
		intro.seek(t)
		var before := _state(intro)
		intro.seek(12.8)
		intro.seek(0.5)
		intro.seek(t)
		assert_eq_deep(_state(intro), before)


func test_nothing_is_left_running() -> void:
	var intro := _open(true)
	await wait_process_frames(SCRIPT.WARM_FRAMES + 2)
	intro._skip()
	await wait_seconds(SCRIPT.FADE_OUT + SCRIPT.FADE_IN + 0.15)
	assert_false(intro.get_node("Music").playing)
	assert_true(intro._menu.get_node("MenuMusic").playing)
	for path: String in ["Fog", "UI/Title"]:
		assert_false(intro.get_node(path).is_visible_in_tree(), path)
	for part: String in ["_body", "_sparks", "_light"]:
		assert_false(intro.get_node("BlueFlame").get(part).is_visible_in_tree(), part)
	assert_eq(get_tree().get_processed_tweens().filter(func(tween: Tween) -> bool: return tween.is_running()).size(), 0, "no tween runs on")
	var before: float = intro._now
	await wait_process_frames(3)
	assert_gt(intro._now, before, "the view stays alive")


func test_the_view_behind_the_menu_drifts_gently() -> void:
	var intro := _open()
	intro.seek(intro.end_at)
	var camera: Camera3D = intro.get_node("Camera3D")
	var from := camera.global_position
	var furthest := 0.0
	for step in 1200:
		var last := camera.global_position
		intro._place_camera(intro.end_at + step * 0.25)
		if step > 0:
			assert_lt(camera.global_position.distance_to(last), 0.5)
		furthest = maxf(furthest, camera.global_position.distance_to(from))
	assert_between(furthest, 5.0, 25.0)


func test_keys_reach_the_menu_after_the_end() -> void:
	var intro := _open()
	intro.seek(intro.end_at)
	await wait_process_frames(2)
	get_viewport().push_input(_key(KEY_DOWN))
	assert_false(intro._skipping)
	assert_true(intro._menu.get_node("Main/Column/Buttons/NewGame").has_focus())
	assert_false(intro._menu.get_node("Background").visible)


func test_the_painted_title_lands_on_the_real_one() -> void:
	var intro := _open()
	intro.seek(intro.menu_at + 0.1)
	await wait_process_frames(2)
	intro.seek(intro.end_at - 0.02)
	var title: Label = intro._menu.get_node("Main/Column/Title")
	var paint: ColorRect = intro.get_node("UI/Title")
	var place := paint.position + Vector2.ONE * SCRIPT.MARGIN
	assert_almost_eq(place, title.global_position + title.get_character_bounds(0).position, Vector2.ONE * 0.1)
	assert_almost_eq(paint.scale, Vector2.ONE, Vector2.ONE * 0.001)
	assert_eq(title.get_character_bounds(title.text.length() - 1).end.x - title.get_character_bounds(0).position.x, SCRIPT.LETTERS.x, "the picture was painted for this text")


func test_the_hidden_menu_is_silent_and_deaf() -> void:
	var intro := _open(true)
	await wait_process_frames(SCRIPT.WARM_FRAMES + 3)
	assert_lt(intro._now, 1.0, "the clock starts after the warm up")
	assert_false(intro._menu.visible)
	assert_false(intro._menu.get_node("MenuMusic").playing)
	assert_true(intro.get_node("Music").playing)
	assert_false(intro._menu.can_process())


func test_the_picture_catches_up_with_its_sound_after_a_freeze() -> void:
	var intro := _open(true)
	var sounds: AudioStreamPlayer = intro.get_node("Sounds")
	assert_true(await wait_until(func() -> bool: return intro._warm == SCRIPT.WARM_FRAMES and intro._now > 0.3, 5.0))
	OS.delay_msec(800)
	await wait_process_frames(4)
	assert_gt(sounds.get_playback_position(), 1.0)
	assert_almost_eq(intro._now, sounds.get_playback_position(), 0.15)


func test_the_flame_flies_without_a_jerk() -> void:
	var intro := _open()
	for rate: float in [30.0, 60.0]:
		var last := Vector3.ZERO
		var pace := Vector3.ZERO
		for step in int((intro.glow_at + 0.15 - intro.spark_at) * rate):
			intro.seek(intro.spark_at + step / rate)
			var place: Vector3 = intro.get_node("BlueFlame").global_position
			var now := (place - last) * rate
			if step > 1 and pace.length() > 5.0:
				assert_lt(rad_to_deg(pace.angle_to(now)), 360.0 / rate, "turn at %.2f, %d fps" % [intro._now, rate])
				assert_lt(absf(now.length() - pace.length()), 1200.0 / rate, "speed at %.2f, %d fps" % [intro._now, rate])
			pace = now
			last = place


func test_the_flame_stays_clear_of_the_island() -> void:
	var intro := _open()
	var body: StaticBody3D = add_child_autofree(StaticBody3D.new())
	for mesh: MeshInstance3D in intro.get_node("FarIsland/Model").find_children("*", "MeshInstance3D", true, false):
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		shape.shape.backface_collision = true
		body.add_child(shape)
		shape.global_transform = mesh.global_transform
	await wait_physics_frames(2)
	var space := intro.get_world_3d().direct_space_state
	var over_land := 0
	var t: float = intro.launch_at
	while t < intro.glow_at + 0.15:
		intro.seek(t)
		var flame: Node3D = intro.get_node("BlueFlame")
		var place := flame.global_position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(place.x, 400.0, place.z), Vector3(place.x, -60.0, place.z)))
		if not hit.is_empty():
			over_land += 1
			assert_gt(place.y - flame.scale.y * 0.38, float(hit["position"].y), "over the ground at %.2f" % t)
		var eye: Vector3 = intro.get_node("Camera3D").global_position
		assert_true(space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, place)).is_empty() or flame.body < 1.0, "in sight at %.2f" % t)
		t += 1.0 / 30.0
	assert_gt(over_land, 60, "the island was really there")
