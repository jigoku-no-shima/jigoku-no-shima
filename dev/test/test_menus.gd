extends GutTest

const START_SCENE := preload("res://menu/start_menu.tscn")
const PICKER_SCENE := preload("res://menu/slot_picker.tscn")
const SETTINGS_SCENE := preload("res://menu/settings_menu.tscn")

var _spot := Vector2(200, 200)


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_each() -> void:
	MenuFocus._pointer = Vector2.INF
	for slot in range(1, Save.SLOT_COUNT + 1):
		Save.delete_slot(slot)


func after_all() -> void:
	for slot in range(1, Save.SLOT_COUNT + 1):
		Save.delete_slot(slot)


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _key(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	_push(key)


func _mouse_motion(relative: Vector2) -> void:
	_spot += relative
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = relative
	motion.position = _spot
	_push(motion)


func _write_slot(slot: int) -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(slot), FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": Save.SAVE_VERSION, "saved_at": int(Time.get_unix_time_from_system()), "systems": {}}))
	file.close()


func _picker(mode: SlotPicker.Mode) -> SlotPicker:
	var picker: SlotPicker = add_child_autofree(PICKER_SCENE.instantiate())
	picker.open(mode)
	return picker


func test_start_menu_highlights_on_key_and_clears_on_mouse() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	var new_game: Button = start.get_node("Main/Column/Buttons/NewGame")
	_key(KEY_DOWN)
	assert_true(new_game.has_focus())
	_mouse_motion(Vector2.ZERO)
	assert_true(new_game.has_focus(), "no movement keeps it")
	_mouse_motion(Vector2(4, 0))
	assert_false(new_game.has_focus(), "real movement clears it")


func test_click_that_moves_while_held_still_presses() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	var new_game: Button = start.get_node("Main/Column/Buttons/NewGame")
	watch_signals(new_game)
	await wait_process_frames(1)
	var spot := new_game.get_global_rect().get_center()
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	gut_layer.visible = false
	_click(spot, true)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(3, 0)
	motion.position = spot + Vector2(3, 0)
	motion.global_position = motion.position
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_push(motion)
	_click(spot + Vector2(3, 0), false)
	gut_layer.visible = true
	assert_signal_emitted(new_game, "pressed")


func _click(spot: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	click.position = spot
	click.global_position = spot
	_push(click)


func test_window_moving_under_a_still_pointer_keeps_the_highlight() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	var new_game: Button = start.get_node("Main/Column/Buttons/NewGame")
	_mouse_motion(Vector2(4, 0))
	_key(KEY_DOWN)
	assert_true(new_game.has_focus())
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(-300, -120)
	motion.position = Vector2(DisplayServer.mouse_get_position() - get_window().position)
	_push(motion)
	assert_true(new_game.has_focus(), "same screen spot keeps it")
	_mouse_motion(Vector2(4, 0))
	assert_false(new_game.has_focus(), "real movement still clears it")


func test_load_picker_shows_dates_and_hides_empty_delete() -> void:
	_write_slot(1)
	var picker := _picker(SlotPicker.Mode.LOAD)
	assert_eq(picker._slot_button(1).text, "Slot 1")
	var date := RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}$")
	assert_not_null(date.search(picker._date_label(1).text), "date to the minute")
	assert_eq(picker._date_label(2).text, "Empty")
	assert_true(picker._slot_button(2).disabled, "empty slot cannot load")
	assert_eq(picker._delete_button(1).modulate.a, 1.0)
	assert_eq(picker._delete_button(2).modulate.a, 0.0, "nothing to delete")


func test_slot_date_darkens_on_the_white_bar() -> void:
	_write_slot(1)
	var picker := _picker(SlotPicker.Mode.LOAD)
	var date := picker._date_label(1)
	assert_eq(date.get_theme_color(&"font_color"), SlotPicker.DATE_IDLE)
	assert_eq(picker._date_label(2).get_theme_color(&"font_color"), SlotPicker.DATE_OFF, "empty slot")
	picker._slot_button(1).grab_focus()
	await wait_process_frames(1)
	assert_eq(date.get_theme_color(&"font_color"), SlotPicker.DATE_LIT)


func test_new_game_picker_has_no_delete_and_takes_empty_slots() -> void:
	var picker := _picker(SlotPicker.Mode.NEW)
	assert_false(picker._delete_button(1).visible)
	assert_false(picker._slot_button(2).disabled)
	assert_eq(picker._title.text, "New Game")


func test_settings_shows_each_volume_as_a_percent() -> void:
	var before := Settings.get_volume("Music")
	var settings: SettingsMenu = add_child_autofree(SETTINGS_SCENE.instantiate())
	Settings.set_volume("Music", 0.35)
	settings.open()
	var value: Label = settings.get_node("Column/Scroll/Rows/Music/Value")
	assert_eq(value.text, "35%")
	settings._slider("Music").value = 0.6
	assert_eq(value.text, "60%", "follows the slider")
	Settings.set_volume("Music", before)


func _tap(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_push(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	_push(release)


func test_escape_and_b_step_back_through_settings_and_controls() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	start._on_settings_pressed()
	(start._settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()
	_key(KEY_ESCAPE)
	assert_false(start._settings._controls.visible, "Escape leaves controls")
	assert_true(start._settings.visible, "back in settings")
	_tap(JOY_BUTTON_B)
	assert_false(start._settings.visible, "B leaves settings")
	assert_true(start._main.visible, "title screen back")
	_key(KEY_ESCAPE)
	assert_true(start._main.visible, "Escape on the title screen does nothing")


func test_escape_closes_the_picker() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	start._on_new_game_pressed()
	assert_true(start._picker.visible)
	_key(KEY_ESCAPE)
	assert_false(start._picker.visible)
	assert_true(start._main.visible)


func test_escape_while_a_picker_box_asks_leaves_the_picker_open() -> void:
	_write_slot(1)
	var start = add_child_autofree(START_SCENE.instantiate())
	start._on_new_game_pressed()
	start._picker._on_slot_pressed(1)
	assert_true(start._picker._confirm.visible, "Overwrite box asks")
	_key(KEY_ESCAPE)
	assert_true(start._picker.visible, "picker stays while the box asks")
	start._picker._confirm.hide()
	_tap(JOY_BUTTON_B)
	assert_false(start._picker.visible, "B leaves the picker once the box is shut")


func test_start_menu_shows_the_version_in_the_corner() -> void:
	var start = add_child_autofree(START_SCENE.instantiate())
	await wait_process_frames(1)
	var label: Label = start.get_node("Main/Version")
	assert_eq(label.text, "v1.0.1")
	assert_true(label.is_visible_in_tree())
	var rect := label.get_global_rect()
	var screen := get_viewport().get_visible_rect().size
	assert_true(rect.end.x <= screen.x and rect.end.y <= screen.y, "fits on screen: %s" % rect)
	assert_gt(rect.position.x, screen.x * 0.5, "right side")
	assert_gt(rect.position.y, screen.y * 0.8, "bottom")
	assert_true(rect.size.x >= label.get_minimum_size().x, "text fits")


func test_every_big_title_takes_its_look_from_the_theme() -> void:
	var titles := {
		"res://menu/slot_picker.tscn": ^"Column/Title",
		"res://menu/settings_menu.tscn": ^"Column/Title",
		"res://menu/controls_menu.tscn": ^"Column/Title",
		"res://menu/credits.tscn": ^"Column/Title",
		"res://menu/pause_menu.tscn": ^"Screen/Main/Title",
		"res://shop/shop.tscn": ^"Screen/NameCard/Name",
		"res://systems/missions/mission_screen.tscn": ^"Screen/Column/Title",
		"res://ui/inventory/inventory_screen.tscn": ^"Dim/Center/Panel/Title",
		"res://ui/ending/ending.tscn": ^"Screen/Column/Title",
		"res://ui/death_screen/death_screen.tscn": ^"Screen/Column/Title",
	}
	for path: String in titles:
		var screen: Node = (load(path) as PackedScene).instantiate()
		var title: Label = screen.get_node(titles[path])
		assert_eq(title.theme_type_variation, &"MenuTitle", path)
		assert_false(title.has_theme_font_override(&"font"), path)
		assert_false(title.has_theme_font_size_override(&"font_size"), path)
		screen.free()
	var logo: Label = add_child_autofree(START_SCENE.instantiate()).get_node(^"Main/Column/Title")
	assert_eq(logo.theme_type_variation, &"MenuTitle")
	assert_false(logo.has_theme_font_override(&"font"))


func test_cancel_comes_before_the_yes_button() -> void:
	var picker := _picker(SlotPicker.Mode.NEW)
	assert_lt(picker._confirm.get_cancel_button().get_index(), picker._confirm.get_ok_button().get_index())


func test_load_picker_can_delete_a_damaged_slot() -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(3), FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	var picker := _picker(SlotPicker.Mode.LOAD)
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	assert_eq(picker._date_label(3).text, "Damaged")
	assert_false(picker._delete_button(3).disabled)
	Save.delete_slot(3)
