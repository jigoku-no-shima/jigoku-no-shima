extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")


class ClickProbe extends Node:
	var presses := 0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			presses += 1


var _paused_at_choice: Array[bool] = []
var _chosen: Array[int] = []


func before_each() -> void:
	_clear_dialogue()
	_paused_at_choice.clear()
	_chosen.clear()
	Dialogue._closed_frame = -10
	Dialogue.choice_made.connect(_record_choice)


func after_each() -> void:
	Dialogue.choice_made.disconnect(_record_choice)
	_show_gut(true)
	_clear_dialogue()
	get_tree().paused = false


func _clear_dialogue() -> void:
	Dialogue.hide_dialogue()
	for label in Dialogue.option_box.get_children():
		label.free()


func _show() -> void:
	var options: Array[String] = ["Shop", "Goodbye"]
	Dialogue.show_dialogue("Hello", options, "Hana")


func _record_choice(index: int) -> void:
	_chosen.append(index)


func _show_gut(on: bool) -> void:
	for layer in get_tree().root.find_children("GutLayer", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = on


func _center_of(option: int) -> Vector2:
	return (Dialogue.option_box.get_child(option) as Control).get_global_rect().get_center()


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		_button(at, pressed)


func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = Vector2(3, 0)
	event.screen_relative = Vector2(3, 0)
	get_viewport().push_input(event, true)


func _escape() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	get_viewport().push_input(key)


func _past_click_delay() -> void:
	await Fixtures.wait_for(get_tree(), func() -> bool: return Time.get_ticks_msec() >= Dialogue._clicks_from_msec, 2.0)


func _record_pause(_index: int) -> void:
	_paused_at_choice.append(get_tree().paused)


func test_showing_pauses_and_hiding_unpauses() -> void:
	_show()
	assert_true(get_tree().paused)
	Dialogue.hide_dialogue()
	assert_false(get_tree().paused)


func test_hiding_keeps_a_pause_it_did_not_make() -> void:
	get_tree().paused = true
	_show()
	Dialogue.hide_dialogue()
	assert_true(get_tree().paused, "another screen's pause stays")


func test_accept_works_while_paused_and_choice_comes_unpaused() -> void:
	_show()
	Dialogue.choice_made.connect(_record_pause, CONNECT_ONE_SHOT)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	get_viewport().push_input(key)
	assert_false(Dialogue.active, "choice taken while paused")
	assert_eq(_paused_at_choice, [false] as Array[bool], "so a choice can open the shop")


func test_a_click_picks_its_choice_and_never_reaches_the_game() -> void:
	var probe: ClickProbe = add_child_autofree(ClickProbe.new())
	_show_gut(false)
	_show()
	await _past_click_delay()
	await get_tree().process_frame
	var at := _center_of(1)
	_button(at, true)
	assert_true(Dialogue.active, "waits for the release")
	_button(at, false)
	assert_eq(_chosen, [1] as Array[int])
	assert_false(Dialogue.active)
	assert_false(get_tree().paused)
	assert_eq(probe.presses, 0, "no sword swing")


func test_a_fighting_click_picks_nothing_as_the_box_opens() -> void:
	_show_gut(false)
	_show()
	await get_tree().process_frame
	_click(_center_of(0))
	assert_true(Dialogue.active, "pressed too soon")
	_button(_center_of(0), true)
	await _past_click_delay()
	_button(_center_of(0), false)
	assert_true(Dialogue.active, "held since before")
	assert_eq(_chosen, [] as Array[int])


func test_the_next_page_takes_clicks_at_once() -> void:
	_show_gut(false)
	_show()
	await _past_click_delay()
	await get_tree().process_frame
	Dialogue.choice_made.connect(func(_index: int) -> void: _show(), CONNECT_ONE_SHOT)
	_click(_center_of(0))
	assert_true(Dialogue.active, "second page")
	await get_tree().process_frame
	_click(_center_of(1))
	assert_eq(_chosen, [0, 1] as Array[int])
	assert_false(Dialogue.active)


func test_moving_the_mouse_lights_one_choice_and_keys_carry_on_from_it() -> void:
	_show_gut(false)
	_show()
	await get_tree().process_frame
	assert_eq(Dialogue._selected, 0)
	_move(_center_of(1))
	assert_eq(Dialogue._selected, 1)
	_move(Vector2(2, 2))
	assert_eq(Dialogue._selected, 1, "keeps its place off the choices")
	Dialogue._step(1)
	assert_eq(Dialogue._selected, 0)
	var lit := Dialogue.panel.get_theme_stylebox(&"focus", &"Button")
	for state: StringName in Dialogue.OPTION_STATES:
		assert_eq((Dialogue.option_box.get_child(0) as Button).get_theme_stylebox(state), lit)
		assert_ne((Dialogue.option_box.get_child(1) as Button).get_theme_stylebox(state), lit, "only one lit")


func test_escape_closes_a_notice_but_never_a_talk() -> void:
	_show()
	_escape()
	assert_true(Dialogue.active, "two choices")
	Dialogue.show_dialogue("Long ago...", ["..."] as Array[String], "Hana")
	_escape()
	assert_true(Dialogue.active, "story page")
	Dialogue.show_dialogue("Obtained 1 Sword", ["OK"] as Array[String], "", true)
	_escape()
	assert_false(Dialogue.active, "notice")
	Dialogue.show_dialogue("Find him", ["OK"] as Array[String], "New Mission", false, "Lost Brother")
	_escape()
	assert_false(Dialogue.active, "mission popup")
	assert_eq(_chosen, [0, 0] as Array[int])


func _show_popup(popup: Dictionary) -> void:
	Dialogue.show_dialogue(popup["text"], ["OK"] as Array[String], "", true, "", "", null, popup.get("item", {}))


func test_an_obtained_box_shows_the_picture_name_and_amount() -> void:
	var sushi := Items.get_item(&"sushi")
	_show_popup(Missions._obtained_popup(sushi, 2))
	assert_true(Dialogue._item.visible)
	assert_true(Dialogue._item_picture.visible)
	assert_eq(Dialogue._item_icon.texture, sushi.icon)
	assert_eq(Dialogue._item_name.text, "Sushi")
	assert_eq(Dialogue._item_amount.text, "\u00d72")
	assert_true(Dialogue._item_amount.visible)
	assert_false(Dialogue.text_label.visible)
	assert_eq(Dialogue.text_label.text, "Obtained 2 Sushi", "kept as data")
	await Fixtures.wait_for(get_tree(), func() -> bool: return not Dialogue._item_tween.is_running(), 2.0)
	assert_eq(Dialogue._item_icon.scale, Vector2.ONE)
	assert_eq(Dialogue._item_name.modulate.a, 1.0)
	_escape()
	assert_false(Dialogue.active, "one press closes it")


func test_an_obtained_box_hides_an_amount_of_one_and_a_missing_picture() -> void:
	var item := ItemData.new()
	item.display_name = "Fisherman's Lucky Straw Hat"
	_show_popup(Missions._obtained_popup(item))
	assert_false(Dialogue._item_amount.visible)
	assert_false(Dialogue._item_picture.visible)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lte(Dialogue._item_name.size.x, Dialogue.NOTICE_HALF_WIDTH * 2.0, "long name wraps")
	assert_eq(Dialogue.panel.size.x, Dialogue.NOTICE_HALF_WIDTH * 2.0)


func test_a_plain_notice_after_an_item_is_plain_again() -> void:
	_show_popup(Missions._obtained_popup(Items.get_item(&"sushi")))
	Dialogue.show_dialogue("Yohei's shop is open", ["OK"] as Array[String], "", true)
	assert_false(Dialogue._item.visible)
	assert_true(Dialogue.text_label.visible)
	assert_false(Dialogue.speaker_label.visible)


func test_the_tracker_and_banner_hide_behind_a_box() -> void:
	var hud := add_child_autofree(HUD_SCENE.instantiate()) as CanvasLayer
	hud.show()
	var tracker := hud.get_node(^"MissionTracker") as Control
	var banner := hud.get_node(^"Banner") as Label
	hud.announce("Shrine unlocked")
	_show()
	tracker._rest(Missions.tracked(), 0)
	hud.announce("Shrine unlocked")
	assert_eq(tracker.modulate.a, 0.0)
	assert_eq(banner.self_modulate.a, 0.0)
	hud.hide()
	hud.show()
	assert_eq(tracker.modulate.a, 0.0, "a cutscene brings the HUD back, not these")
	Dialogue.hide_dialogue()
	_show()
	assert_eq(tracker.modulate.a, 0.0, "second box in a row")
	Dialogue.hide_dialogue()
	assert_eq(tracker.modulate.a, 1.0)
	assert_eq(banner.self_modulate.a, 1.0)


func test_a_box_open_as_the_hud_leaves_closes_cleanly() -> void:
	var hud := HUD_SCENE.instantiate()
	add_child(hud)
	_show()
	hud.free()
	Dialogue.hide_dialogue()
	var next: Node = add_child_autofree(HUD_SCENE.instantiate())
	assert_eq((next.get_node(^"MissionTracker") as Control).modulate.a, 1.0, "next game starts with it shown")
	assert_false(get_tree().paused)


func test_the_old_mouse_mode_waits_for_the_next_screen_to_close() -> void:
	var player: Node = add_child_autofree(Node.new())
	player.add_to_group(&"player")
	_show()
	Dialogue._mouse_mode_before = Input.MOUSE_MODE_CAPTURED
	Dialogue.hide_dialogue()
	_show()
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.1)
	assert_eq(Dialogue._mouse_mode_before, Input.MOUSE_MODE_CAPTURED, "kept across pages")
	Dialogue.hide_dialogue()
	get_tree().paused = true
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.1)
	assert_eq(Dialogue._mouse_mode_before, Input.MOUSE_MODE_CAPTURED, "a shop opened, still kept")
	get_tree().paused = false
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.1)
	assert_eq(Dialogue._mouse_mode_before, Input.MOUSE_MODE_VISIBLE, "given back")


func test_one_tilt_of_the_stick_moves_one_choice() -> void:
	Dialogue.show_dialogue("Hello", ["Shop", "Rumor", "Goodbye"] as Array[String], "Hana")
	for tilt: float in [0.6, 0.8]:
		_tilt(tilt)
	assert_eq(Dialogue._selected, 1)
	_tilt(0.0)
	_tilt(0.9)
	assert_eq(Dialogue._selected, 2, "a new tilt counts")
	_tilt(0.0)


func _tilt(amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = amount
	Input.parse_input_event(event)
	Input.flush_buffered_events()
