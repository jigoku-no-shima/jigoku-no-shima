extends GutTest

const SETTINGS_SCENE := preload("res://menu/settings_menu.tscn")
const SETTINGS_SCRIPT := preload("res://systems/settings.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const THEME := preload("res://menu/menu_theme.tres")
const PAUSE_SCENE := preload("res://menu/pause_menu.tscn")


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real settings"
	return false


func before_each() -> void:
	Settings.reset_bindings()
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func after_each() -> void:
	Settings.reset_bindings()
	Engine.max_fps = 0
	get_tree().paused = false


func after_all() -> void:
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func _key_event(physical: Key, keycode: Key = KEY_NONE, pressed := true) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = physical
	key.keycode = keycode if keycode != KEY_NONE else physical
	key.pressed = pressed
	return key


func _key(physical: Key, keycode: Key = KEY_NONE) -> void:
	get_viewport().push_input(_key_event(physical, keycode))


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	get_viewport().push_input(event)


func _tilt(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	get_viewport().push_input(event)


func _open_controls() -> ControlsMenu:
	var holder: Control = add_child_autofree(Control.new())
	holder.theme = THEME
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var settings: SettingsMenu = SETTINGS_SCENE.instantiate()
	holder.add_child(settings)
	settings.open()
	(settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()
	await wait_process_frames(1)
	return settings._controls


func _cell(controls: ControlsMenu, row: String, column: String) -> Button:
	return controls.find_child(row, true, false).get_node(column) as Button


func test_a_remapped_key_fires_the_action_and_the_old_key_does_not() -> void:
	var controls := await _open_controls()
	var cell := _cell(controls, "Jump", "Keys")
	assert_eq(cell.text, "Space")
	cell.pressed.emit()
	assert_eq(cell.text, "Press a key")
	_key(KEY_G)
	assert_eq(cell.text, "G")
	assert_true(controls.visible, "the key did nothing else")
	Input.parse_input_event(_key_event(KEY_G))
	Input.flush_buffered_events()
	assert_true(Input.is_action_pressed(&"jump"), "G jumps")
	Input.parse_input_event(_key_event(KEY_G, KEY_NONE, false))
	Input.flush_buffered_events()
	assert_false(Input.is_action_pressed(&"jump"))
	assert_false(InputMap.event_is_action(_key_event(KEY_SPACE), &"jump"), "Space no longer jumps")
	assert_eq(ControlsMenu.pad_name(&"jump"), "A", "pad side untouched")


func test_keys_are_kept_by_physical_key() -> void:
	var controls := await _open_controls()
	_cell(controls, "Jump", "Keys").pressed.emit()
	_key(KEY_Y, KEY_Z)
	assert_eq(Settings._config.get_value("bindings", "jump/keys"), {"key": KEY_Y})
	var bound: Array = InputMap.action_get_events(&"jump").filter(func(e: InputEvent) -> bool: return e is InputEventKey)
	assert_eq(bound.size(), 1)
	assert_eq(bound[0].physical_keycode, KEY_Y)
	assert_eq(bound[0].keycode, KEY_NONE, "never by the layout's letter")


func test_saved_bindings_and_frame_pacing_apply_at_startup() -> void:
	Settings.set_binding(&"jump", false, _key_event(KEY_G))
	Settings.set_binding(&"attack", true, null)
	Settings.set_frame_cap(30)
	Settings.set_vsync(false)
	Settings.save()
	InputMap.load_from_project_settings()
	Engine.max_fps = 0
	var fresh: Node = SETTINGS_SCRIPT.new()
	var modes: Array = []
	fresh._set_vsync_mode = func(mode: int) -> void: modes.append(mode)
	add_child_autofree(fresh)
	assert_eq(ControlsMenu.key_name(&"jump"), "G")
	assert_eq(ControlsMenu.pad_name(&"jump"), "A")
	assert_eq(ControlsMenu.pad_name(&"attack"), ControlsMenu.NONE, "an emptied side stays empty")
	assert_eq(Engine.max_fps, 30)
	assert_eq(modes, [DisplayServer.VSYNC_DISABLED])


func _start_with_saved(bindings: Dictionary) -> void:
	for id: String in bindings:
		Settings._config.set_value("bindings", id, bindings[id])
	Settings.save()
	InputMap.load_from_project_settings()
	add_child_autofree(SETTINGS_SCRIPT.new())


func test_dodge_is_on_ctrl() -> void:
	_start_with_saved({"jump/keys": {"key": KEY_G}})
	assert_eq(ControlsMenu.key_name(&"dodge"), "Ctrl")
	assert_eq(ControlsMenu.pad_name(&"dodge"), "Y")
	assert_true(InputMap.event_is_action(_key_event(KEY_CTRL), &"dodge"))


func test_dodge_keeps_its_old_key_when_a_save_uses_ctrl() -> void:
	_start_with_saved({"block/keys": {"key": KEY_CTRL}})
	assert_eq(ControlsMenu.key_name(&"block"), "Ctrl")
	assert_eq(ControlsMenu.key_name(&"dodge"), "F")
	assert_eq(ControlsMenu.pad_name(&"dodge"), "Y")


func test_a_chosen_dodge_key_stays() -> void:
	_start_with_saved({"dodge/keys": {"key": KEY_V}, "run/keys": {"key": KEY_CTRL}})
	assert_eq(ControlsMenu.key_name(&"dodge"), "V")
	assert_eq(ControlsMenu.key_name(&"run"), "Ctrl")


func test_unknown_saved_binding_errors_and_is_skipped() -> void:
	var file := FileAccess.open(Settings.PATH, FileAccess.WRITE)
	file.store_string("[bindings]\n\nfly/keys={\"key\": 71}\njump/feet={\"key\": 71}\n")
	file.close()
	var fresh: Node = SETTINGS_SCRIPT.new()
	fresh._set_vsync_mode = func(_mode: int) -> void: pass
	add_child_autofree(fresh)
	assert_push_error("unknown binding 'fly/keys'")
	assert_push_error("unknown binding 'jump/feet'")
	assert_eq(ControlsMenu.key_name(&"jump"), "Space")


func test_escape_and_b_cancel_without_leaving_the_page() -> void:
	var controls := await _open_controls()
	var keys := _cell(controls, "Jump", "Keys")
	keys.pressed.emit()
	_key(KEY_ESCAPE)
	assert_eq(keys.text, "Space")
	assert_eq(ControlsMenu.key_name(&"jump"), "Space")
	var pad := _cell(controls, "Jump", "Pad")
	pad.pressed.emit()
	_pad(JOY_BUTTON_B)
	assert_eq(pad.text, "A")
	assert_eq(ControlsMenu.pad_name(&"jump"), "A")
	assert_true(controls.visible, "cancel stays on the page")
	assert_false(Settings._config.has_section("bindings"))
	_key(KEY_G)
	assert_eq(ControlsMenu.key_name(&"jump"), "Space", "no capture left running")


func test_keys_wait_for_their_own_device() -> void:
	var controls := await _open_controls()
	var keys := _cell(controls, "Jump", "Keys")
	keys.pressed.emit()
	_pad(JOY_BUTTON_Y)
	assert_eq(keys.text, "Press a key", "a pad button never lands on the keys side")
	_key(KEY_G)
	assert_eq(ControlsMenu.key_name(&"jump"), "G")
	assert_eq(ControlsMenu.pad_name(&"jump"), "A")


func test_a_taken_key_swaps_with_its_owner() -> void:
	var controls := await _open_controls()
	_cell(controls, "Jump", "Keys").pressed.emit()
	_key(KEY_E)
	assert_eq(ControlsMenu.key_name(&"jump"), "E")
	assert_eq(ControlsMenu.key_name(&"interact"), "Space")
	assert_eq(_cell(controls, "Interact", "Keys").text, "Space")
	assert_eq(controls._note.text, "Interact moved to Space")


func test_menu_actions_refuse_menu_buttons() -> void:
	var controls := await _open_controls()
	var cell := _cell(controls, "Pause", "Pad")
	cell.pressed.emit()
	_pad(JOY_BUTTON_A)
	assert_eq(ControlsMenu.pad_name(&"pause"), "Start")
	assert_string_contains(controls._note.text, "Menus need A")
	assert_eq(cell.text, "Press a button", "still waiting")
	_pad(JOY_BUTTON_Y)
	assert_string_contains(controls._note.text, "Menus need Y", "Y takes half a stack in the bag")
	_pad(JOY_BUTTON_LEFT_STICK)
	assert_eq(ControlsMenu.pad_name(&"pause"), "L3")


func test_no_two_rows_share_a_default() -> void:
	var controls := await _open_controls()
	assert_true(&"island_map" in controls._row_names)
	for action: StringName in controls._row_names:
		for event in InputMap.action_get_events(action):
			for other: StringName in controls._row_names:
				if other != action:
					assert_false(InputMap.event_is_action(event, other, true), "%s: %s and %s" % [ControlsMenu.event_name(event), action, other])


func test_map_swaps_with_missions_and_takes_its_d_pad_button_back() -> void:
	var controls := await _open_controls()
	_cell(controls, "Map", "Keys").pressed.emit()
	_key(KEY_J)
	assert_eq(ControlsMenu.key_name(&"island_map"), "J")
	assert_eq(ControlsMenu.key_name(&"missions"), "M")
	var pad := _cell(controls, "Map", "Pad")
	pad.pressed.emit()
	_pad(JOY_BUTTON_DPAD_UP)
	assert_eq(ControlsMenu.pad_name(&"island_map"), "D-pad up")
	assert_eq(ControlsMenu.pad_name(&"equip_toggle"), "D-pad down")
	pad.pressed.emit()
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(ControlsMenu.pad_name(&"island_map"), "D-pad down")
	assert_eq(ControlsMenu.pad_name(&"equip_toggle"), "D-pad up")
	_cell(controls, "Missions", "Pad").pressed.emit()
	_pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(ControlsMenu.pad_name(&"missions"), "Back", "the D-pad moves through the mission list")


func test_menu_actions_refuse_the_mission_scroll_keys() -> void:
	var controls := await _open_controls()
	_cell(controls, "Inventory", "Keys").pressed.emit()
	_key(KEY_PAGEUP)
	assert_eq(ControlsMenu.key_name(&"inventory"), "Tab")
	assert_string_contains(controls._note.text, "Menus need")


func test_a_swap_never_hands_a_menu_button_to_a_menu_action() -> void:
	var controls := await _open_controls()
	_cell(controls, "Jump", "Pad").pressed.emit()
	_pad(JOY_BUTTON_START)
	assert_eq(ControlsMenu.pad_name(&"jump"), "A")
	assert_eq(ControlsMenu.pad_name(&"pause"), "Start")
	assert_eq(controls._note.text, "Start is taken by Pause")


func test_move_takes_one_key_per_direction() -> void:
	var controls := await _open_controls()
	var cell := _cell(controls, "Move", "Keys")
	cell.pressed.emit()
	assert_eq(cell.text, "Key for Forward")
	_key(KEY_I)
	assert_eq(cell.text, "Key for Left")
	_key(KEY_J)
	_key(KEY_K)
	_key(KEY_L)
	assert_eq(cell.text, "I J K L")
	for pair in [[&"forward", "I"], [&"left", "J"], [&"back", "K"], [&"right", "L"]]:
		assert_eq(ControlsMenu.key_name(pair[0]), pair[1], pair[0])


func test_one_stick_tilt_binds_one_direction() -> void:
	var controls := await _open_controls()
	var cell := _cell(controls, "Move", "Pad")
	cell.pressed.emit()
	for value in [-0.6, -0.9, -1.0]:
		_tilt(JOY_AXIS_RIGHT_Y, value)
	assert_eq(cell.text, "Button for Left", "one step for the whole tilt")
	_tilt(JOY_AXIS_RIGHT_Y, 0.0)
	_tilt(JOY_AXIS_RIGHT_X, -1.0)
	assert_eq(cell.text, "Button for Back")
	_key(KEY_ESCAPE)
	assert_eq(ControlsMenu.pad_name(&"forward"), "Right stick")
	assert_eq(ControlsMenu.pad_name(&"left"), "Right stick")
	assert_eq(ControlsMenu.pad_name(&"back"), "Left stick", "cancel keeps the rest")
	_tilt(JOY_AXIS_RIGHT_X, 0.0)


func test_reset_restores_every_default() -> void:
	var controls := await _open_controls()
	Settings.set_binding(&"jump", false, _key_event(KEY_G))
	Settings.set_binding(&"inventory", true, null)
	assert_eq(_cell(controls, "Jump", "Keys").text, "G")
	(controls.get_node("Column/Buttons/Reset") as Button).pressed.emit()
	assert_eq(ControlsMenu.key_name(&"jump"), "Space")
	assert_eq(ControlsMenu.pad_name(&"inventory"), "LB")
	assert_eq(_cell(controls, "Jump", "Keys").text, "Space")
	assert_eq(_cell(controls, "Inventory", "Pad").text, "LB")
	assert_false(Settings._config.has_section("bindings"), "nothing left to load")


func test_notes_name_the_remapped_key() -> void:
	Settings.set_binding(&"missions", false, _key_event(KEY_N))
	assert_eq(ControlsMenu.button_name(&"missions", false), "N", "mission popup note reads this")


func test_interact_prompt_names_the_remapped_key() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var area = player.get_node("InteractionArea")
	var target: Node3D = add_child_autofree(Node3D.new())
	area._nearby.append(target)
	area._update_prompt()
	assert_eq(Dialogue.prompt_label.text, "Press E to talk")
	Settings.set_binding(&"interact", false, _key_event(KEY_T))
	assert_eq(Dialogue.prompt_label.text, "Press T to talk")
	Dialogue.hide_prompt()


func test_pause_menu_leaves_a_running_capture_alone() -> void:
	var menu: Node = add_child_autofree(PAUSE_SCENE.instantiate())
	menu.open()
	get_tree().paused = false
	var settings: SettingsMenu = menu.get_node("Screen/SettingsMenu")
	(menu.get_node("Screen/Main/Buttons/Settings") as Button).pressed.emit()
	(settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()
	await wait_process_frames(1)
	var cell := _cell(settings._controls, "Pause", "Keys")
	cell.pressed.emit()
	_key(KEY_ESCAPE)
	assert_true(menu.visible, "Escape only cancelled")
	assert_true(settings._controls.visible)
	cell.pressed.emit()
	_key(KEY_P)
	assert_eq(ControlsMenu.key_name(&"pause"), "P")
	assert_true(settings._controls.visible, "the new pause key was only bound")
	_key(KEY_P)
	assert_false(menu.visible, "then it closes the menu")


func test_moving_one_stick_direction_leaves_the_opposite_one() -> void:
	var controls := await _open_controls()
	_cell(controls, "Move", "Pad").pressed.emit()
	_tilt(JOY_AXIS_LEFT_Y, -1.0)
	_tilt(JOY_AXIS_LEFT_Y, 0.0)
	_pad(JOY_BUTTON_B)
	var values := []
	for action: StringName in [&"forward", &"back"]:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				values.append(signf(event.axis_value))
	assert_eq(values, [-1.0, 1.0])


func test_drop_refuses_the_keys_the_shrine_map_needs() -> void:
	var controls := await _open_controls()
	_cell(controls, "Drop", "Keys").pressed.emit()
	_key(KEY_ENTER)
	assert_string_contains(controls._note.text, "Menus need Enter")
	assert_eq(ControlsMenu.key_name(&"drop"), "Q")
