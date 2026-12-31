extends GutTest

const START_SCENE := preload("res://menu/start_menu.tscn")
const CREDITS_SCENE := preload("res://menu/credits.tscn")
const ENDING_SCENE := preload("res://ui/ending/ending.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")


class EmptyStage:
	extends Node3D

	func show_at(_time: float) -> void:
		pass

	func finish() -> void:
		pass


func before_each() -> void:
	MenuFocus._pointer = Vector2.INF


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.action_release(&"ui_down")


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _key(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	_push(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	_push(release)


func _tap(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_push(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	_push(release)


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_credits_open_from_the_start_menu_and_close_with_escape_and_b() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	(start.get_node("Main/Column/Buttons/Credits") as Button).pressed.emit()
	assert_true(start._credits.visible, "credits open")
	assert_false(start._main.visible, "title hidden")
	_key(KEY_ESCAPE)
	assert_false(start._credits.visible, "Escape closes credits")
	assert_true(start._main.visible, "title back")
	(start.get_node("Main/Column/Buttons/Credits") as Button).pressed.emit()
	_tap(JOY_BUTTON_B)
	assert_false(start._credits.visible, "B closes credits")
	assert_true(start._main.visible)


func test_keys_reach_the_credits_button_and_back() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	var credits_button: Button = start.get_node("Main/Column/Buttons/Credits")
	await wait_process_frames(1)
	_key(KEY_DOWN)
	for i in 5:
		if _focused() == credits_button:
			break
		_key(KEY_DOWN)
	assert_eq(_focused(), credits_button, "Down reaches Credits")
	_key(KEY_ENTER)
	assert_true(start._credits.visible, "Enter opens credits")
	await wait_process_frames(1)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	var back: Button = start._credits.get_node("Column/Buttons/Back")
	assert_eq(_focused(), back, "pad reaches Back")
	_tap(JOY_BUTTON_A)
	assert_false(start._credits.visible, "A on Back closes credits")
	assert_true(start._main.visible)


func test_credits_list_every_section_and_roll_on_their_own() -> void:
	var credits: Credits = add_child_autofree(CREDITS_SCENE.instantiate())
	credits.open()
	var text := PackedStringArray()
	for label in credits.get_node("Column/Scroll/Pages/List").get_children():
		if label is Label:
			text.append(label.text)
	for heading in ["Team", "Made With", "Fonts", "Audio", "Special Thanks"]:
		assert_has(text, heading)
	for who in ["Norman Haydaer", "Daniel Avalos", "Kian Hernando", "Andrew Ortega", "Open Sans", "Reggae One"]:
		assert_has(text, who)
	await wait_process_frames(2)
	var scroll: ScrollContainer = credits.get_node("Column/Scroll")
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "list is taller than the view")
	await wait_seconds(0.5)
	assert_gt(scroll.get_v_scroll_bar().value, 5.0, "rolls by itself")


func test_licenses_hold_godot_terrain3d_and_open_sans_texts() -> void:
	var credits: Credits = add_child_autofree(CREDITS_SCENE.instantiate())
	credits.open()
	credits.show_licenses()
	var licenses: RichTextLabel = credits.get_node("Column/Scroll/Pages/Licenses")
	assert_true(licenses.visible)
	var text := licenses.get_parsed_text()
	assert_string_contains(text, Engine.get_license_text().strip_edges().get_slice("\n", 0))
	assert_string_contains(text, "Godot Engine contributors")
	assert_string_contains(text, "Cory Petkovsek")
	assert_string_contains(text, "SIL OPEN FONT LICENSE")
	assert_string_contains(text, "The Open Sans Project Authors")
	assert_string_contains(text, "The Reggae Project Authors")
	assert_string_contains(text, "FreeType")
	_key(KEY_ESCAPE)
	assert_true(credits.visible, "Escape steps back to the credits")
	assert_false(licenses.visible)


func test_held_down_scrolls_the_licenses() -> void:
	var credits: Credits = add_child_autofree(CREDITS_SCENE.instantiate())
	credits.open()
	credits.show_licenses()
	await wait_process_frames(2)
	var bar: VScrollBar = credits.get_node("Column/Scroll").get_v_scroll_bar()
	await wait_seconds(0.2)
	assert_eq(bar.value, 0.0, "licenses never roll by themselves")
	Input.action_press(&"ui_down")
	await wait_seconds(0.2)
	Input.action_release(&"ui_down")
	assert_gt(bar.value, 30.0)


func test_export_ships_the_license_files() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var count := 0
	for section in presets.get_sections():
		if not presets.has_section_key(section, "include_filter"):
			continue
		count += 1
		var filter: String = presets.get_value(section, "include_filter")
		for path: String in Credits.LICENSE_FILES.values():
			assert_true(FileAccess.file_exists(path), path)
			assert_string_contains(filter, path.trim_prefix("res://"))
	assert_gt(count, 0)


func _ending() -> Node:
	var ending: Node = add_child_autofree(ENDING_SCENE.instantiate())
	get_tree().paused = true
	ending._final = true
	ending._stage = EmptyStage.new()
	ending.add_child(ending._stage)
	ending._open_title()
	return ending


func _play_goes_on(ending: Node) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return ending._stage == null and not ending._leaving, 4.0)


func _roll_to_the_end(credits: Credits) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	credits._scroll.get_v_scroll_bar().value = 100000.0
	await get_tree().process_frame
	await get_tree().process_frame


func test_the_ending_rolls_its_credits_by_itself_then_play_goes_on() -> void:
	var ending := _ending()
	var credits: Credits = ending._credits
	assert_true(get_tree().paused)
	assert_false(credits.visible, "The End first")
	Engine.time_scale = 6.0
	var end := Time.get_ticks_msec() + 4000
	while not credits.visible and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	assert_true(credits.visible, "credits with no press")
	assert_eq(credits._back_button.text, "Keep Exploring")
	assert_false(credits._licenses_button.visible, "one way on")
	assert_true(get_tree().paused, "still paused under the credits")
	while credits.modulate.a < 1.0:
		assert_eq(credits._scroll.scroll_vertical, 0, "nothing rolls by unseen")
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	assert_gt(credits._scroll.get_v_scroll_bar().value, 0.0, "then they roll")
	assert_null(_focused(), "a mashed button never skips them")
	_key(KEY_ENTER)
	assert_true(credits.visible)
	await _roll_to_the_end(credits)
	assert_eq(_focused(), credits._back_button, "ready once they have rolled")
	_tap(JOY_BUTTON_A)
	assert_true(await _play_goes_on(ending))
	assert_false(ending._screen.visible, "ending closes with the credits")
	assert_false(get_tree().paused, "play goes on")


func test_enter_and_a_click_leave_the_ending_too() -> void:
	for click: bool in [false, true]:
		var ending := _ending()
		ending._show_credits()
		await _roll_to_the_end(ending._credits)
		if click:
			var cover: CanvasLayer = get_tree().root.find_child("GutLayer", true, false)
			if cover != null:
				cover.hide()
			for pressed: bool in [true, false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = ending._credits._back_button.get_global_rect().get_center()
				event.global_position = event.position
				event.pressed = pressed
				get_viewport().push_input(event, true)
			if cover != null:
				cover.show()
		else:
			_key(KEY_ENTER)
		assert_true(await _play_goes_on(ending))
		assert_false(ending._screen.visible, "click" if click else "Enter")
		assert_false(get_tree().paused)


func test_the_ending_can_be_skipped_with_escape_and_b() -> void:
	var ending := _ending()
	_key(KEY_ESCAPE)
	assert_true(ending._credits.visible, "Escape cuts The End short")
	assert_true(ending._screen.visible)
	_tap(JOY_BUTTON_B)
	assert_true(await _play_goes_on(ending))
	assert_false(ending._screen.visible, "B closes them")
	assert_false(get_tree().paused)
	await wait_seconds(ending.TITLE_SECONDS + ending.TITLE_HOLD + 0.3)
	assert_false(ending._credits.is_visible_in_tree(), "they never come back")
	assert_false(get_tree().paused)


func test_the_title_menu_keeps_its_own_credits() -> void:
	var credits: Credits = add_child_autofree(CREDITS_SCENE.instantiate())
	credits.open()
	assert_eq(credits._back_button.text, "Back")
	assert_true(credits._licenses_button.visible)
	await _roll_to_the_end(credits)
	assert_null(_focused())
