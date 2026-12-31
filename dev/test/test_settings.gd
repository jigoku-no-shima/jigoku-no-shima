extends GutTest

const SETTINGS_SCENE := preload("res://menu/settings_menu.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real settings"
	return false


func before_each() -> void:
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func after_each() -> void:
	Engine.max_fps = 0
	Input.action_release(&"run")


func after_all() -> void:
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _key(keycode: Key, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	key.echo = echo
	_push(key)


func _stick(value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = value
	Input.parse_input_event(motion)


func _write_settings(text: String) -> void:
	var file := FileAccess.open(Settings.PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _open_settings() -> SettingsMenu:
	var settings: SettingsMenu = add_child_autofree(SETTINGS_SCENE.instantiate())
	settings.open()
	await wait_process_frames(1)
	settings._display.grab_focus()
	return settings


func test_fresh_install_reads_windowed() -> void:
	assert_eq(Settings.get_display_mode(), "windowed")


func test_each_mode_survives_a_write_and_fresh_read() -> void:
	for mode: String in Settings.DISPLAY_MODES:
		Settings.set_display_mode(mode)
		Settings.save()
		Settings._load()
		assert_eq(Settings.get_display_mode(), mode)


func test_unknown_saved_word_errors_and_reads_windowed() -> void:
	_write_settings("[display]\n\nmode=\"huge\"\n")
	Settings._load()
	assert_push_error("unknown display mode 'huge'")
	assert_eq(Settings.get_display_mode(), "windowed")


func test_window_cannot_shrink_below_the_design_size() -> void:
	assert_eq(get_window().min_size, Vector2i(1152, 648))


func test_unknown_word_is_refused() -> void:
	Settings.set_display_mode("huge")
	assert_push_error("unknown display mode 'huge'")
	assert_eq(Settings.get_display_mode(), "windowed")
	assert_false(Settings._changed)


func test_each_word_maps_to_its_window_mode() -> void:
	assert_eq(Settings.window_mode("windowed"), DisplayServer.WINDOW_MODE_WINDOWED)
	assert_eq(Settings.window_mode("fullscreen"), DisplayServer.WINDOW_MODE_FULLSCREEN, "borderless kind, never exclusive")


func test_close_request_saves_only_after_a_change() -> void:
	Settings.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(FileAccess.file_exists(Settings.PATH), "nothing changed")
	Settings.set_display_mode("fullscreen")
	assert_true(Settings._changed)
	Settings.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(FileAccess.file_exists(Settings.PATH), "change written")
	assert_false(Settings._changed)
	Settings._load()
	assert_eq(Settings.get_display_mode(), "fullscreen")


func test_volume_change_also_marks_changed() -> void:
	Settings.set_volume("Music", Settings.get_volume("Music"))
	assert_true(Settings._changed)
	Settings.save()
	assert_false(Settings._changed)


func test_screen_shows_saved_mode_without_applying() -> void:
	_write_settings("[display]\n\nmode=\"fullscreen\"\n")
	Settings._load()
	var settings := await _open_settings()
	assert_eq(settings._display._value.text, "Fullscreen")
	assert_false(Settings._changed, "opening applies nothing")


func test_picker_steps_wraps_and_sets_the_mode() -> void:
	var settings := await _open_settings()
	var picker := settings._display
	watch_signals(picker)
	_key(KEY_RIGHT)
	assert_eq(picker._value.text, "Fullscreen")
	assert_eq(Settings.get_display_mode(), "fullscreen")
	assert_signal_emitted_with_parameters(picker, "changed", [1])
	_key(KEY_RIGHT)
	assert_eq(Settings.get_display_mode(), "windowed", "right wraps to the start")
	_key(KEY_LEFT)
	assert_eq(Settings.get_display_mode(), "fullscreen", "left wraps to the end")
	_key(KEY_ENTER)
	assert_eq(Settings.get_display_mode(), "windowed", "accept steps forward and wraps")
	picker._left.pressed.emit()
	assert_eq(Settings.get_display_mode(), "fullscreen", "left arrow click")
	picker._right.pressed.emit()
	assert_eq(Settings.get_display_mode(), "windowed", "right arrow click")
	assert_true(picker.has_focus(), "left and right never leave the row")


func test_picker_ignores_key_echoes() -> void:
	var settings := await _open_settings()
	_key(KEY_RIGHT)
	_key(KEY_RIGHT, true)
	_key(KEY_RIGHT, true)
	assert_eq(Settings.get_display_mode(), "fullscreen", "one step for a held key")
	assert_true(settings._display.has_focus())


func test_picker_steps_once_per_stick_tilt() -> void:
	var settings := await _open_settings()
	for value in [-0.6, -0.9, -1.0, -0.8]:
		_stick(value)
		await wait_process_frames(1)
	assert_eq(Settings.get_display_mode(), "fullscreen", "one step left for the whole tilt")
	_stick(0.0)
	await wait_process_frames(1)
	_stick(-1.0)
	await wait_process_frames(1)
	assert_eq(Settings.get_display_mode(), "windowed", "a new tilt steps again")
	assert_true(settings._display.has_focus())
	_stick(0.0)
	await wait_process_frames(1)


func test_up_and_down_leave_the_picker() -> void:
	var settings := await _open_settings()
	_key(KEY_UP)
	assert_true(settings._slider("SFX").has_focus(), "up to the SFX slider")
	settings._display.grab_focus()
	_key(KEY_DOWN)
	assert_true(settings._resolution.has_focus(), "down to Resolution")
	_key(KEY_DOWN)
	assert_true(settings._vsync.has_focus(), "down to VSync")
	assert_eq(Settings.get_display_mode(), "windowed", "moving off steps nothing")
	assert_eq(Settings.get_render_scale(), 1.0, "moving off steps no scale")


func test_waypoint_starts_on_and_its_picker_turns_it_off_for_good() -> void:
	assert_true(Settings.get_waypoint())
	var settings := await _open_settings()
	assert_eq(settings._waypoint._value.text, "On")
	settings._waypoint.grab_focus()
	_key(KEY_RIGHT)
	assert_eq(settings._waypoint._value.text, "Off")
	assert_false(Settings.get_waypoint())
	settings.close()
	Settings._load()
	assert_false(Settings.get_waypoint(), "kept after a fresh read")
	settings.open()
	assert_eq(settings._waypoint._value.text, "Off")


func test_hints_start_on_and_their_picker_turns_them_off_for_good() -> void:
	assert_true(Settings.get_hints())
	var settings := await _open_settings()
	assert_eq(settings._hints._value.text, "On")
	settings._hints.grab_focus()
	_key(KEY_RIGHT)
	assert_eq(settings._hints._value.text, "Off")
	assert_false(Settings.get_hints())
	settings.close()
	Settings._load()
	assert_false(Settings.get_hints(), "kept after a fresh read")
	settings.open()
	assert_eq(settings._hints._value.text, "Off")


func test_hints_label_fits_its_column() -> void:
	var settings := await _open_settings()
	var label: Label = settings.get_node("Column/Scroll/Rows/Hints/Label")
	assert_lte(label.get_minimum_size().x, settings.get_node("Column/Scroll/Rows/Waypoint/Label").size.x, "one line, as wide as the others")
	assert_almost_eq(settings._hints.get_global_rect().position.x, settings._waypoint.get_global_rect().position.x, 0.5)


func test_every_row_and_button_fits_the_design_height() -> void:
	var settings := await _open_settings()
	var back: Button = settings.get_node("Column/Buttons/Back")
	assert_lte(back.get_global_rect().end.y, 648.0)


func test_focus_lights_both_arrows_and_the_choice() -> void:
	var settings := await _open_settings()
	var picker := settings._display
	assert_eq(picker._left.texture_normal, OptionPicker.ARROW_LIT)
	assert_eq(picker._right.texture_normal, OptionPicker.ARROW_LIT)
	assert_eq(picker._value.get_theme_color(&"font_color"), Color.WHITE)
	picker.release_focus()
	assert_eq(picker._left.texture_normal, OptionPicker.ARROW)
	assert_eq(picker._right.texture_normal, OptionPicker.ARROW)
	assert_false(picker._value.has_theme_color_override(&"font_color"), "back to the label style")
	assert_eq(picker._right.texture_hover, OptionPicker.ARROW_LIT, "hover lights one arrow")


func test_picker_spans_the_slider_track() -> void:
	var settings := await _open_settings()
	var slider := settings._slider("SFX").get_global_rect()
	var picker := settings._display.get_global_rect()
	assert_almost_eq(picker.position.x, slider.position.x, 0.5)
	assert_almost_eq(picker.end.x, slider.end.x, 0.5)


func test_look_speeds_start_at_one_and_clamp() -> void:
	for device: String in Settings.LOOK_DEVICES:
		assert_eq(Settings.get_look_speed(device), 1.0, device)
	Settings.set_look_speed("mouse", 5.0)
	assert_eq(Settings.get_look_speed("mouse"), Settings.LOOK_MAX)
	Settings.set_look_speed("stick", 0.0)
	assert_eq(Settings.get_look_speed("stick"), Settings.LOOK_MIN)
	assert_true(Settings._changed)


func test_look_speeds_survive_a_write_and_fresh_read() -> void:
	Settings.set_look_speed("mouse", 0.45)
	Settings.set_look_speed("stick", 1.7)
	Settings.save()
	Settings._load()
	assert_almost_eq(Settings.get_look_speed("mouse"), 0.45, 0.0001)
	assert_almost_eq(Settings.get_look_speed("stick"), 1.7, 0.0001)


func test_saved_look_speed_out_of_range_reads_clamped() -> void:
	_write_settings("[controls]\n\nmouse=9.0\nstick=-1.0\n")
	Settings._load()
	assert_eq(Settings.get_look_speed("mouse"), Settings.LOOK_MAX)
	assert_eq(Settings.get_look_speed("stick"), Settings.LOOK_MIN)


func test_unknown_look_device_is_refused() -> void:
	Settings.set_look_speed("pen", 1.5)
	assert_push_error("unknown look device 'pen'")
	assert_false(Settings._changed)


func test_new_settings_start_at_their_defaults() -> void:
	assert_true(Settings.get_vsync())
	assert_eq(Settings.get_frame_cap(), 0)
	assert_eq(Settings.get_brightness(), 1.0)
	assert_eq(Settings.get_fov(), Settings.FOV_DEFAULT)
	assert_false(Settings.get_invert_y())
	assert_false(Settings.get_hold_run())


func test_new_settings_survive_a_write_and_fresh_read() -> void:
	Settings.set_vsync(false)
	Settings.set_frame_cap(60)
	Settings.set_brightness(1.3)
	Settings.set_fov(90.0)
	Settings.set_invert_y(true)
	Settings.set_hold_run(true)
	Settings.save()
	Settings._load()
	assert_false(Settings.get_vsync())
	assert_eq(Settings.get_frame_cap(), 60)
	assert_almost_eq(Settings.get_brightness(), 1.3, 0.0001)
	assert_eq(Settings.get_fov(), 90.0)
	assert_true(Settings.get_invert_y())
	assert_true(Settings.get_hold_run())


func test_saved_values_out_of_range_read_safe() -> void:
	_write_settings("[display]\n\nframe_cap=75\nbrightness=9.0\nfov=10.0\n")
	Settings._load()
	assert_eq(Settings.get_frame_cap(), 0)
	assert_eq(Settings.get_brightness(), Settings.BRIGHTNESS_MAX)
	assert_eq(Settings.get_fov(), Settings.FOV_MIN)


func test_frame_cap_sets_max_fps_and_refuses_unknown_caps() -> void:
	Settings.set_frame_cap(144)
	assert_eq(Engine.max_fps, 144)
	Settings.set_frame_cap(75)
	assert_push_error("unknown frame cap 75")
	assert_eq(Engine.max_fps, 144)
	assert_eq(Settings.get_frame_cap(), 144)
	Settings.set_frame_cap(0)
	assert_eq(Engine.max_fps, 0)


func test_vsync_switches_the_window_mode() -> void:
	var modes: Array = []
	var real: Callable = Settings._set_vsync_mode
	Settings._set_vsync_mode = func(mode: int) -> void: modes.append(mode)
	Settings.set_vsync(false)
	Settings.set_vsync(true)
	Settings._set_vsync_mode = real
	assert_eq(modes, [DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED])


func test_brightness_rides_every_world_through_mood_swaps() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	add_child_autofree(world)
	assert_eq(world.camera_attributes.exposure_multiplier, 1.0, "set as the world enters")
	Settings.set_brightness(1.4)
	assert_almost_eq(world.camera_attributes.exposure_multiplier, 1.4, 0.0001)
	var mood: Environment = world.environment.duplicate()
	mood.ambient_light_energy = 0.2
	world.environment = mood
	assert_almost_eq(world.camera_attributes.exposure_multiplier, 1.4, 0.0001, "a mood swaps only the environment")
	Settings.set_brightness(0.7)
	assert_almost_eq(world.camera_attributes.exposure_multiplier, 0.7, 0.0001, "live inside a mood")
	var later := WorldEnvironment.new()
	add_child_autofree(later)
	assert_almost_eq(later.camera_attributes.exposure_multiplier, 0.7, 0.0001, "a world loaded later")


func test_fov_reaches_the_player_camera_on_spawn_and_live() -> void:
	var unready: Player = PLAYER_SCENE.instantiate()
	assert_eq(unready.get_node("SpringArmPivot/SpringArm3D/Camera3D").fov, Settings.FOV_DEFAULT, "default keeps the old view")
	unready.free()
	Settings.set_fov(90.0)
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	assert_eq(player.camera.fov, 90.0)
	Settings.set_fov(65.0)
	assert_eq(player.camera.fov, 65.0)
	Settings.set_fov(500.0)
	assert_eq(player.camera.fov, Settings.FOV_MAX)


func _pitch_turn(player: Player, by_stick: bool) -> float:
	var before := player.spring_arm.rotation.x
	if by_stick:
		player._look_stick = Vector2(0, 1)
		player._process(0.1)
		player._look_stick = Vector2.ZERO
	else:
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(0, 10)
		player._unhandled_input(motion)
	return player.spring_arm.rotation.x - before


func test_invert_y_flips_mouse_and_stick_pitch() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	player.set_process(false)
	for by_stick in [false, true]:
		var normal := _pitch_turn(player, by_stick)
		Settings.set_invert_y(true)
		var inverted := _pitch_turn(player, by_stick)
		Settings.set_invert_y(false)
		assert_lt(normal, 0.0, "down looks down, stick %s" % by_stick)
		assert_almost_eq(inverted, -normal, 0.00001, "stick %s" % by_stick)


func test_hold_run_runs_only_while_held() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SHIFT
	press.pressed = true
	Settings.set_hold_run(true)
	player._unhandled_input(press)
	assert_false(player.wants_run(), "a press alone toggles nothing")
	Input.action_press(&"run")
	assert_true(player.wants_run())
	Input.action_release(&"run")
	assert_false(player.wants_run(), "release stops the run")
	Settings.set_hold_run(false)
	player._unhandled_input(press)
	assert_true(player.wants_run(), "toggle mode keeps running after release")


func test_new_rows_show_saved_values_and_set_them() -> void:
	Settings.set_frame_cap(120)
	Settings.set_fov(80.0)
	Settings.set_hold_run(true)
	var settings := await _open_settings()
	assert_eq(settings._vsync._value.text, "On")
	assert_eq(settings._frame_cap._value.text, "120")
	assert_eq(settings._slider("FOV").value, 80.0)
	assert_eq(settings.get_node("Column/Scroll/Rows/FOV/Value").text, "80°")
	assert_eq(settings._invert_y._value.text, "Off")
	assert_eq(settings._run._value.text, "Hold")
	settings._frame_cap.step(1)
	assert_eq(Engine.max_fps, 144)
	settings._frame_cap.step(1)
	assert_eq(settings._frame_cap._value.text, "Off")
	assert_eq(Engine.max_fps, 0)
	settings._slider("Brightness").value = 1.25
	assert_almost_eq(Settings.get_brightness(), 1.25, 0.0001)
	assert_eq(settings.get_node("Column/Scroll/Rows/Brightness/Value").text, "125%")
	settings._slider("FOV").value = 95.0
	assert_eq(Settings.get_fov(), 95.0)
	settings._invert_y.step(1)
	assert_true(Settings.get_invert_y())
	settings._run.step(1)
	assert_false(Settings.get_hold_run())
	settings._vsync.step(1)
	assert_false(Settings.get_vsync())
	Settings.set_vsync(true)


func test_down_walks_every_row_into_view_then_controls() -> void:
	var settings := await _open_settings()
	var rows := settings._rows.get_children()
	var first: Control = rows[0].get_node("Slider")
	first.grab_focus()
	var view := settings._scroll.get_global_rect()
	for i in range(1, rows.size()):
		_key(KEY_DOWN)
		await wait_process_frames(2)
		var row: Control = rows[i]
		var target: Control = row.get_node("Slider") if row.has_node("Slider") else row.get_node("Picker")
		assert_true(target.has_focus(), "down to %s" % row.name)
		assert_true(view.grow(0.5).encloses(row.get_global_rect()), "%s scrolled into view" % row.name)
	_key(KEY_DOWN)
	assert_true(settings.get_node("Column/Buttons/Controls").has_focus(), "last row down to Controls")
	_key(KEY_DOWN)
	assert_true(settings.get_node("Column/Buttons/Controls").has_focus(), "nothing below Controls")
	var back: Button = settings.get_node("Column/Buttons/Back")
	back.grab_focus()
	_key(KEY_DOWN)
	assert_true(back.has_focus(), "nothing below Back, though hidden rows sit there")
	_key(KEY_UP)
	assert_true(rows[-1].get_node("Picker").has_focus(), "Back up to the last row")
	settings.get_node("Column/Buttons/Controls").grab_focus()
	_key(KEY_UP)
	assert_true(rows[-1].get_node("Picker").has_focus(), "Controls up to the last row")
	for i in range(rows.size() - 1, 0, -1):
		_key(KEY_UP)
	await wait_process_frames(2)
	assert_true(first.has_focus(), "back up to the top")
	assert_true(view.grow(0.5).encloses(rows[0].get_global_rect()), "top row back in view")


func test_each_frame_waits_for_the_sound_mixer_even_paused() -> void:
	for paused: bool in [false, true]:
		get_tree().paused = paused
		var held := Semaphore.new()
		var mixer := Thread.new()
		await get_tree().process_frame
		mixer.start(func() -> void:
			AudioServer.lock()
			held.post()
			OS.delay_msec(200)
			AudioServer.unlock())
		held.wait()
		var start := Time.get_ticks_msec()
		await get_tree().process_frame
		await get_tree().process_frame
		var waited := Time.get_ticks_msec() - start
		mixer.wait_to_finish()
		get_tree().paused = false
		assert_gt(waited, 150, "waits for the mixer, paused %s" % paused)


func test_a_settings_file_with_code_in_it_never_runs() -> void:
	Engine.set_meta(&"settings_ran", false)
	var source := "extends RefCounted\nfunc _init() -> void:\n\tEngine.set_meta(&\"settings_ran\", true)\n"
	_write_settings("[display]\n\nfov=90.0\nmode=Object(RefCounted,\"script\":Object(GDScript,\"script/source\":\"%s\"))\n" % source.c_escape())
	Settings._load()
	assert_push_error("holds more than plain values")
	assert_false(Engine.get_meta(&"settings_ran"), "code never ran")
	assert_eq(Settings.get_display_mode(), "windowed")
	assert_eq(Settings.get_fov(), Settings.FOV_DEFAULT)
