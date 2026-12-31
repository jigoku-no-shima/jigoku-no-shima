extends GutTest

const SETTINGS_SCENE := preload("res://menu/settings_menu.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const THEME := preload("res://menu/menu_theme.tres")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real settings"
	return false


func before_each() -> void:
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func after_all() -> void:
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func _key(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	get_viewport().push_input(key)


func _open_settings() -> SettingsMenu:
	var holder: Control = add_child_autofree(Control.new())
	holder.theme = THEME
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var settings: SettingsMenu = SETTINGS_SCENE.instantiate()
	holder.add_child(settings)
	settings.open()
	await wait_process_frames(1)
	return settings


func _open_controls() -> SettingsMenu:
	var settings := await _open_settings()
	(settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()
	await wait_process_frames(1)
	return settings


func _row(controls: ControlsMenu, row_name: String) -> Array:
	var row := controls.find_child(row_name, true, false)
	assert_not_null(row, row_name)
	if row == null:
		return []
	return [row.get_node("Action").text, row.get_node("Keys").text, row.get_node("Pad").text]


func test_controls_button_swaps_pages_and_back_returns() -> void:
	var settings := await _open_controls()
	assert_true(settings._controls.visible)
	assert_false(settings._column.visible, "settings rows hidden")
	(settings._controls.get_node("Column/Buttons/Back") as Button).pressed.emit()
	assert_false(settings._controls.visible)
	assert_true(settings._column.visible)
	assert_true(settings.visible, "still in settings")


func test_back_leaves_controls_before_settings() -> void:
	var settings := await _open_controls()
	watch_signals(settings)
	settings.back()
	assert_false(settings._controls.visible)
	assert_true(settings.visible)
	assert_signal_not_emitted(settings, "closed")
	settings.back()
	assert_false(settings.visible)
	assert_signal_emitted(settings, "closed")


func test_settings_reopen_on_their_main_page() -> void:
	var settings := await _open_controls()
	settings.close()
	settings.open()
	assert_true(settings._column.visible)
	assert_false(settings._controls.visible)


func test_rows_read_the_input_map() -> void:
	var settings := await _open_controls()
	var controls := settings._controls
	var expected := {
		"Move": ["Move", "W A S D", "Left stick"],
		"Look": ["Look", "Mouse", "Right stick"],
		"Run": ["Run", "Shift", "L3"],
		"Jump": ["Jump", "Space", "A"],
		"Attack": ["Attack", "Left click", "RT"],
		"Block": ["Block", "Right click", "LT"],
		"Dodge": ["Dodge", "Ctrl", "Y"],
		"LockOn": ["Lock on", "Middle click", "RB"],
		"Interact": ["Interact", "E", "X"],
		"Drop": ["Drop", "Q", "B"],
		"HotbarSlot": ["Hotbar slot", "1 to 5", ControlsMenu.NONE],
		"NextSlot": ["Next slot", "Wheel down", "D-pad right"],
		"PreviousSlot": ["Previous slot", "Wheel up", "D-pad left"],
		"Equip": ["Equip", "X", "D-pad up"],
		"Inventory": ["Inventory", "Tab", "LB"],
		"Map": ["Map", "M", "D-pad down"],
		"Missions": ["Missions", "J", "Back"],
		"Pause": ["Pause", "Escape", "Start"],
	}
	for row_name: String in expected:
		assert_eq(_row(controls, row_name), expected[row_name], row_name)


func test_names_follow_a_changed_binding() -> void:
	InputMap.add_action(&"test_controls")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	InputMap.action_add_event(&"test_controls", trigger)
	assert_eq(ControlsMenu.pad_name(&"test_controls"), "LT")
	assert_eq(ControlsMenu.key_name(&"test_controls"), ControlsMenu.NONE)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	InputMap.action_add_event(&"test_controls", key)
	assert_eq(ControlsMenu.key_name(&"test_controls"), "G")
	InputMap.erase_action(&"test_controls")


func test_lb_belongs_to_the_bag_alone() -> void:
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			var button := event as InputEventJoypadButton
			if button == null:
				continue
			if button.button_index == JOY_BUTTON_LEFT_SHOULDER:
				assert_eq(action, &"inventory", "LB only opens the bag")
			if action == &"inventory":
				assert_ne(button.button_index, JOY_BUTTON_START, "Start is the pause button")


func _pad_press() -> void:
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_RIGHT_STICK
	button.pressed = true
	get_viewport().push_input(button)


func test_missions_note_the_device_used_last() -> void:
	_pad_press()
	assert_true(Missions._using_pad)
	_key(KEY_F9)
	assert_false(Missions._using_pad)


func test_sliders_show_saved_speeds_and_set_them() -> void:
	Settings.set_look_speed("mouse", 0.5)
	Settings.set_look_speed("stick", 1.25)
	var settings := await _open_controls()
	var controls := settings._controls
	assert_eq(controls._slider("mouse").value, 0.5)
	assert_eq(controls.get_node("Column/Speeds/Mouse/Value").text, "50%")
	assert_eq(controls._slider("stick").value, 1.25)
	assert_eq(controls.get_node("Column/Speeds/Stick/Value").text, "125%")
	controls._slider("mouse").value = 1.5
	assert_almost_eq(Settings.get_look_speed("mouse"), 1.5, 0.0001)
	assert_eq(controls.get_node("Column/Speeds/Mouse/Value").text, "150%")
	for device: String in Settings.LOOK_DEVICES:
		var slider := controls._slider(device)
		assert_almost_eq(slider.min_value, Settings.LOOK_MIN, 0.0001, device)
		assert_almost_eq(slider.max_value, Settings.LOOK_MAX, 0.0001, device)


func test_closing_settings_from_controls_saves_the_speeds() -> void:
	var settings := await _open_controls()
	settings._controls._slider("stick").value = 0.3
	settings.close()
	assert_true(FileAccess.file_exists(Settings.PATH))
	Settings._load()
	assert_almost_eq(Settings.get_look_speed("stick"), 0.3, 0.0001)


func test_keys_move_from_mouse_to_stick_to_the_bindings_and_back() -> void:
	var settings := await _open_controls()
	var controls := settings._controls
	controls._slider("mouse").grab_focus()
	_key(KEY_DOWN)
	assert_true(controls._slider("stick").has_focus(), "down to the stick slider")
	_key(KEY_DOWN)
	var focused := controls.get_viewport().gui_get_focus_owner()
	assert_eq(focused.get_parent().name, &"Move", "down to the first binding row")
	_key(KEY_UP)
	assert_true(controls._slider("stick").has_focus(), "up to the stick slider")
	_cell_of(controls, "Pause", "Keys").grab_focus()
	_key(KEY_DOWN)
	assert_true(controls.get_node("Column/Buttons").is_ancestor_of(controls.get_viewport().gui_get_focus_owner()), "down from the last row to the buttons")


func test_every_binding_cell_takes_focus_and_steps_down() -> void:
	var settings := await _open_controls()
	var controls := settings._controls
	for list: VBoxContainer in controls._lists:
		var rows := list.get_children().filter(func(row: Node) -> bool: return row is HBoxContainer and row.get_node("Keys") is Button)
		for column in ["Keys", "Pad"]:
			(rows[0].get_node(column) as Button).grab_focus()
			for i in range(1, rows.size()):
				_key(KEY_DOWN)
				assert_true(rows[i].get_node(column).has_focus(), "%s %s" % [rows[i].name, column])


func _cell_of(controls: ControlsMenu, row: String, column: String) -> Control:
	return controls.find_child(row, true, false).get_node(column)


func test_page_fits_the_window() -> void:
	var settings := await _open_controls()
	var screen := Rect2(Vector2.ZERO, Vector2(1152, 648))
	var column: Control = settings._controls.get_node("Column")
	assert_true(screen.encloses(column.get_global_rect()), "column %s on screen" % column.get_global_rect())
	for list: VBoxContainer in settings._controls._lists:
		for row in list.get_children():
			if row is HBoxContainer:
				assert_true(row.get_combined_minimum_size().x <= list.size.x + 0.5, "%s fits its column" % row.name)


func test_mouse_look_scales_with_its_speed() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(10, 0)
	for speed in [2.0, 0.5]:
		Settings.set_look_speed("mouse", speed)
		var before := player.spring_arm_pivot.rotation.y
		player._unhandled_input(motion)
		assert_almost_eq(player.spring_arm_pivot.rotation.y - before, -10 * Player.MOUSE_SENSITIVITY * speed, 0.00001, "speed %s" % speed)


func test_stick_look_scales_with_its_speed() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	player.set_process(false)
	for speed in [2.0, 0.5]:
		Settings.set_look_speed("stick", speed)
		player._look_stick = Vector2(1, 0)
		var before := player.spring_arm_pivot.rotation.y
		player._process(0.1)
		assert_almost_eq(player.spring_arm_pivot.rotation.y - before, -Player.STICK_LOOK_SPEED * speed * 0.1, 0.00001, "speed %s" % speed)


func test_holding_lt_presses_block() -> void:
	for value in [1.0, 0.0]:
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value = value
		Input.parse_input_event(trigger)
		Input.flush_buffered_events()
		assert_eq(Input.is_action_pressed(&"block"), value > 0.5, "trigger at %s" % value)


func test_settings_rows_scroll_inside_the_design_height() -> void:
	var settings := await _open_settings()
	var screen := Rect2(Vector2.ZERO, Vector2(1152, 648))
	assert_true(screen.encloses(settings._column.get_global_rect()), "column %s on screen" % settings._column.get_global_rect())
	assert_gt(settings._rows.size.y, settings._scroll.size.y, "more rows than fit, so they scroll")
	assert_eq(settings._column.size.x, 420.0, "buttons never widen the rows")


func test_look_lines_up_with_the_rows_around_it() -> void:
	var settings := await _open_controls()
	var controls: ControlsMenu = settings.get_node("ControlsMenu")
	for cell: String in ["Keys", "Pad"]:
		var look: Label = controls.find_child("Look", true, false).get_node(cell)
		var run: Button = controls.find_child("Run", true, false).get_node(cell)
		assert_eq(look.global_position.x, run.global_position.x)
		assert_eq(look.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT), run.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT))


func test_painting_card_stays_off_the_bag() -> void:
	Inventory.load_state({})
	Inventory.add(&"painting_gate", 1)
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	bag.open()
	await get_tree().process_frame
	bag._set_nav(true)
	bag._slots[0].grab_focus()
	await get_tree().process_frame
	assert_true(bag._info.visible)
	for slot: Control in bag._slots:
		assert_false(bag._info.get_global_rect().intersects(slot.get_global_rect()))
	bag.close()
	assert_false(bag._info.visible)
	Inventory.load_state({})