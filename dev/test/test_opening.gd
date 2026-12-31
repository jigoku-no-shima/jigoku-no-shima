extends GutTest

const OPENING := preload("res://ui/opening/opening.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")

var _opening: CanvasLayer

func before_each() -> void:
	get_tree().paused = false
	Save.play_opening = false

func after_each() -> void:
	Input.action_release(&"ui_accept")
	if is_instance_valid(_opening):
		_opening.free()
	get_tree().paused = false
	Save.play_opening = false

func _spawn() -> CanvasLayer:
	_opening = OPENING.instantiate()
	add_child(_opening)
	return _opening

func test_without_new_game_it_removes_itself() -> void:
	var opening := _spawn()
	assert_true(opening.is_queued_for_deletion(), "no opening on continue or load")
	assert_false(get_tree().paused)

func test_plays_once_paused_then_hold_skips() -> void:
	Save.play_opening = true
	var opening := _spawn()
	assert_false(Save.play_opening, "flag used up")
	assert_true(get_tree().paused, "world waits behind the video")
	assert_true(is_instance_valid(opening._film) and opening._playing, "the film runs")
	Input.action_press(&"ui_accept")
	var gone := await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_opening), 4.0)
	assert_true(gone, "holding skips and fades out")
	assert_false(get_tree().paused, "world runs again")

func test_a_tap_does_not_skip() -> void:
	Save.play_opening = true
	var opening := _spawn()
	Input.action_press(&"ui_accept")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.4)
	Input.action_release(&"ui_accept")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 1.0)
	assert_true(is_instance_valid(opening) and not opening.is_queued_for_deletion(), "short press keeps playing")
	assert_true(get_tree().paused)


func test_the_circle_fills_while_held_and_empties_on_release() -> void:
	Save.play_opening = true
	var opening := _spawn()
	var ring: Control = opening.get_node("Screen/Skip/Ring")
	var drawn: Array[float] = []
	ring.draw.connect(func() -> void: drawn.append(opening._held))
	assert_gt(ring.get_global_rect().position.x, opening.get_node("Screen/Skip").get_global_rect().end.x, "beside the text")
	assert_true(get_viewport().get_visible_rect().encloses(ring.get_global_rect()), "on screen")
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		drawn.clear()
		Input.action_press(action)
		await Fixtures.wait_for(get_tree(), func() -> bool: return opening._held > 0.4, 3.0)
		Input.action_release(action)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_gt(drawn.max(), 0.2, "%s fills it" % action)
		assert_eq(opening._held, 0.0, "%s let go" % action)
		assert_eq(drawn.back(), 0.0, "drawn empty again")
	assert_true(opening._playing, "still playing")


func test_the_gamepad_button_in_the_text_skips() -> void:
	Save.play_opening = true
	var opening := _spawn()
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	Input.parse_input_event(button)
	var gone := await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_opening), 4.0)
	var release := button.duplicate() as InputEventJoypadButton
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	assert_true(gone, "holding A skips")


func test_skip_line_names_the_real_buttons() -> void:
	Save.play_opening = true
	var opening := _spawn()
	var skip: Label = opening.get_node("Screen/Skip")
	assert_eq(skip.text, "Hold %s or %s to skip" % [ControlsMenu.key_name(&"ui_accept"), ControlsMenu.key_name(&"ui_cancel")])
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_RIGHT_STICK
	button.pressed = true
	get_viewport().push_input(button)
	assert_eq(skip.text, "Hold A or B to skip")
	assert_lt(skip.get_global_rect().end.x, get_viewport().get_visible_rect().size.x)


func test_leaving_in_the_middle_brings_the_popups_back(skipping: bool = use_parameters([false, true])) -> void:
	Save.play_opening = true
	var opening := _spawn()
	opening._player = autofree(Player.new())
	opening._hide_layers()
	assert_false(Dialogue.visible, "hidden during the film")
	if skipping:
		opening._cut_short()
	opening.free()
	assert_true(Dialogue.visible, "back after leaving")


func test_a_layer_freed_during_the_opening_does_not_stop_the_hud() -> void:
	var opening: Node = load("res://ui/opening/opening.gd").new()
	var gone := CanvasLayer.new()
	var stays := CanvasLayer.new()
	add_child_autofree(stays)
	stays.hide()
	opening._hidden.assign([gone, stays])
	gone.free()
	opening._fade_hud(0.5)
	assert_true(stays.visible)
	opening._hidden.clear()
	opening.free()
