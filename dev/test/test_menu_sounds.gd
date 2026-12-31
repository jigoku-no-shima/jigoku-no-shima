extends GutTest

const START_SCENE := preload("res://menu/start_menu.tscn")
const PICKER_SCENE := preload("res://menu/slot_picker.tscn")
const PAUSE_SCENE := preload("res://menu/pause_menu.tscn")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const MISSIONS_SCENE := preload("res://systems/missions/mission_screen.tscn")
const SHOP_SCENE := preload("res://shop/shop.tscn")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const PICKER_ROW := preload("res://menu/option_picker.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")

var _sounds: AudioStreamPlayer
var _move: CountingStream
var _confirm: CountingStream
var _back: CountingStream


class CountingStream extends AudioStream:
	var plays := 0
	static var generator := AudioStreamGenerator.new()

	func _instantiate_playback() -> AudioStreamPlayback:
		plays += 1
		return generator.instantiate_playback()


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	Fixtures.register_items()


func before_each() -> void:
	MenuFocus._pointer = Vector2.INF
	Inventory.load_state({})
	Money.set_balance(100)
	_sounds = Dialogue.sounds
	_move = CountingStream.new()
	_confirm = CountingStream.new()
	_back = CountingStream.new()
	_sounds.move_sound = _move
	_sounds.confirm_sound = _confirm
	_sounds.back_sound = _back


func after_each() -> void:
	_sounds.stop()
	_sounds.stream = null
	_sounds.move_sound = null
	_sounds.confirm_sound = null
	_sounds.back_sound = null
	get_tree().paused = false
	Dialogue.hide_dialogue()
	for label in Dialogue.option_box.get_children():
		label.free()
	for slot in range(1, Save.SLOT_COUNT + 1):
		Save.delete_slot(slot)
	Inventory.load_state({})
	Money.set_balance(0)


func _add(scene: PackedScene) -> Node:
	var node := scene.instantiate()
	add_child_autofree(node)
	await get_tree().process_frame
	await get_tree().process_frame
	_heard()
	return node


func _heard() -> Array:
	var counts := [_move.plays, _confirm.plays, _back.plays]
	_move.plays = 0
	_confirm.plays = 0
	_back.plays = 0
	return counts


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(keycode: Key) -> Array:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		_send(key)
	await get_tree().process_frame
	return _heard()


func _point(spot: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = spot
	motion.global_position = spot
	motion.relative = Vector2(3, 0)
	motion.screen_relative = Vector2(3, 0)
	_send(motion)
	await get_tree().process_frame


func _click(spot: Vector2) -> void:
	for down in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = spot
		press.global_position = spot
		press.pressed = down
		_send(press)
		await get_tree().process_frame


func _wait(msec: int) -> void:
	var end := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _gut_layers(shown: bool) -> void:
	for layer in get_tree().root.find_children("GutLayer", "CanvasLayer", true, false):
		layer.visible = shown


func test_the_player_sits_on_sfx_and_runs_while_paused() -> void:
	get_tree().paused = true
	assert_eq(_sounds.bus, &"SFX")
	assert_true(_sounds.can_process())


func test_title_moves_confirms_and_steps_back() -> void:
	var start := await _add(START_SCENE)
	assert_eq(await _key(KEY_DOWN), [1, 0, 0], "first highlight")
	assert_eq(await _key(KEY_DOWN), [1, 0, 0])
	start.get_node("Main/Column/Buttons/Settings").grab_focus()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 0], "focus moved by code is silent")
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "into settings")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "out of settings")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 0], "nothing to leave")


func test_controls_page_and_options() -> void:
	var start := await _add(START_SCENE)
	var settings: SettingsMenu = start.get_node("SettingsMenu")
	start._on_settings_pressed()
	settings.get_node("Column/Buttons/Controls").grab_focus()
	await get_tree().process_frame
	_heard()
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "into controls")
	var controls: ControlsMenu = settings.get_node("ControlsMenu")
	controls._cells[2]["cell"].grab_focus()
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "start a rebind")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "give up on it")
	assert_true(controls.visible)
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "back to settings")
	settings.get_node("Column/Scroll/Rows/InvertY/Picker").grab_focus()
	assert_eq(await _key(KEY_RIGHT), [0, 1, 0], "change an option")
	assert_eq(await _key(KEY_RIGHT), [0, 1, 0])


func test_credits_licenses_page_steps_back_twice() -> void:
	var start := await _add(START_SCENE)
	start._on_credits_pressed()
	start.get_node("Credits").show_licenses()
	await get_tree().process_frame
	_heard()
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1])
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1])


func test_slot_picker_and_its_boxes() -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(1), FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": Save.SAVE_VERSION, "saved_at": 1000, "systems": {}}))
	file.close()
	var picker: SlotPicker = await _add(PICKER_SCENE)
	picker.open(SlotPicker.Mode.LOAD)
	picker._delete_button(1).grab_focus()
	await get_tree().process_frame
	_heard()
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "ask")
	var box: ConfirmationDialog = picker.get_node("DeleteConfirm")
	assert_true(box.visible)
	box.get_cancel_button().pressed.emit()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 1], "cancel")
	picker._on_delete_pressed(1)
	box.get_ok_button().pressed.emit()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 1, 0], "delete")
	picker.get_node("Column/Back").pressed.emit()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 1], "leave")


func test_pause_menu_while_paused_and_silent_once_hidden() -> void:
	var pause := await _add(PAUSE_SCENE)
	pause.open()
	assert_true(get_tree().paused)
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 0], "opening is silent")
	assert_eq(await _key(KEY_DOWN), [1, 0, 0])
	assert_true(_sounds.playing)
	assert_eq(await _key(KEY_DOWN), [1, 0, 0])
	pause._on_settings_pressed()
	pause.close()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 1], "closing from settings is one sound")
	for keycode: Key in [KEY_DOWN, KEY_UP, KEY_ENTER]:
		assert_eq(await _key(keycode), [0, 0, 0], "hidden")


func test_mouse_hover_moves_once_and_a_click_only_confirms() -> void:
	_gut_layers(false)
	var start := await _add(START_SCENE)
	var button: Button = start.get_node("Main/Column/Buttons/Settings")
	var spot := button.get_global_transform_with_canvas() * (button.size / 2)
	spot = get_viewport().get_screen_transform() * spot
	await _point(Vector2(2, 2))
	await _wait(150)
	_heard()
	await _point(spot)
	assert_true(button.is_hovered())
	assert_eq(_heard(), [1, 0, 0])
	await _point(spot + Vector2(2, 0))
	assert_eq(_heard(), [0, 0, 0], "still on it")
	await _click(spot)
	assert_eq(_heard(), [0, 1, 0])
	assert_true(start.get_node("SettingsMenu").visible)
	_gut_layers(true)


func test_dialogue_choices() -> void:
	Dialogue.show_dialogue("Hello", ["Shop", "Goodbye"] as Array[String])
	assert_eq(await _key(KEY_DOWN), [1, 0, 0])
	assert_eq(await _key(KEY_UP), [1, 0, 0])
	assert_eq(await _key(KEY_ENTER), [0, 1, 0])
	assert_eq(await _key(KEY_DOWN), [0, 0, 0], "closed")
	Dialogue.show_dialogue("Hello", ["Next"] as Array[String])
	assert_eq(await _key(KEY_DOWN), [0, 0, 0], "one choice, nowhere to move")


func test_bag_carries_and_closes() -> void:
	Inventory.add(Fixtures.FISH, 3)
	var bag := await _add(BAG_SCENE)
	bag.open()
	var full := 0
	while Inventory.slot(full).is_empty():
		full += 1
	bag._set_nav(true)
	bag._slots[full].grab_focus()
	await get_tree().process_frame
	_heard()
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "pick up")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "put back")
	assert_true(bag.visible)
	assert_eq(await _key(KEY_RIGHT), [1, 0, 0])
	assert_eq(await _key(KEY_ENTER), [0, 0, 0], "an empty slot does nothing")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 0], "its own sound instead")
	assert_eq(bag._open_audio.stream, bag.close_sound)
	assert_eq(await _key(KEY_RIGHT), [0, 0, 0], "hidden")


func test_mission_screen() -> void:
	var screen := await _add(MISSIONS_SCENE)
	screen.open()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 0])
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1])


func test_shop_asks_buys_refuses_and_closes() -> void:
	var item_sound := CountingStream.new()
	var hud := await _add(HUD_SCENE)
	hud.item_sound = item_sound
	var shop := await _add(SHOP_SCENE)
	var entry := StockEntry.new()
	entry.item_id = Fixtures.FISH
	var stock := ShopStock.new()
	stock.id = &"test_sounds"
	stock.sells.assign([entry])
	shop.open(stock, "Hana")
	shop._rows[0].grab_focus()
	await get_tree().process_frame
	assert_eq(_heard(), [0, 0, 0], "opening is silent")
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "ask")
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "say no")
	assert_true(shop.visible)
	assert_eq(item_sound.plays, 0)
	await _key(KEY_ENTER)
	assert_eq(await _key(KEY_RIGHT), [1, 0, 0], "to yes")
	assert_eq(await _key(KEY_ENTER), [0, 1, 0], "say yes")
	assert_eq(Inventory.count(Fixtures.FISH), 1)
	assert_eq(item_sound.plays, 1)
	Money.set_balance(0)
	await get_tree().process_frame
	_heard()
	assert_eq(await _key(KEY_ENTER), [0, 0, 0], "refused, only the deny sound")
	assert_true(shop._deny_audio.playing)
	assert_eq(await _key(KEY_ESCAPE), [0, 0, 1], "leave")
	assert_eq(item_sound.plays, 1)


func test_empty_slots_stay_silent() -> void:
	_sounds.move_sound = null
	_sounds.confirm_sound = null
	_sounds.back_sound = null
	await _add(START_SCENE)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	assert_false(_sounds.playing)
	assert_null(_sounds.stream)
