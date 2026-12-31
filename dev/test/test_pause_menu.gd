extends GutTest

const PAUSE_SCENE := preload("res://menu/pause_menu.tscn")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const TITLE_PATH := "res://intro/intro.tscn"
const SLOT := 3
const Fixtures := preload("res://dev/test/fixtures.gd")

var _spot := Vector2(200, 200)


class EscapeProbe extends Node:
	var escapes := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			escapes += 1


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_each() -> void:
	MenuFocus._pointer = Vector2.INF


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_dialogue()
	_unblock_slot()
	Save._slot = 0
	Save._failed = false


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Inventory.load_state({})
	Money.set_balance(0)


func _add_menu() -> Node:
	return add_child_autofree(PAUSE_SCENE.instantiate())


func _open(menu: Node) -> void:
	menu.open()
	get_tree().paused = false


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _key(keycode: Key, pressed := true, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = pressed
	key.echo = echo
	_push(key)


func _tap(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_push(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	_push(release)


func _mouse_motion(relative: Vector2) -> void:
	_spot += relative
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = relative
	motion.position = _spot
	_push(motion)


func _click(control: Control) -> void:
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	gut_layer.visible = false
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = control.get_global_rect().get_center()
		click.global_position = click.position
		_push(click)
	gut_layer.visible = true


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press(menu: Node, button: String) -> void:
	(menu.get_node("Screen/Main/Buttons/" + button) as Button).pressed.emit()


func _scene_is(path: String) -> Callable:
	return func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == path


func _slot_written() -> bool:
	return Save.slot_exists(SLOT)


func _shown(menu: Node) -> String:
	var status: SaveStatus = menu._status
	if status.modulate.a == 0.0:
		return ""
	if status._saving_text.modulate.a == 1.0:
		return "Saving"
	return status._result_text.text


func _block_slot() -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.slot_path(SLOT))


func _unblock_slot() -> void:
	if DirAccess.dir_exists_absolute(Save.slot_path(SLOT)):
		DirAccess.remove_absolute(Save.slot_path(SLOT))


func _start_game() -> Node:
	assert_true(Save.start_new_game(SLOT))
	Save.play_opening = false
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _scene_is(Save.GAME_SCENE).call() and not Save.is_loading(), 60), "game scene opened")
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 5), "mission popup shown")
	Fixtures.close_popup()
	return get_tree().current_scene.get_node("PauseMenu")


func test_without_a_slot_save_is_greyed_out_and_quits_skip_saving() -> void:
	Save._slot = 0
	var menu = _add_menu()
	menu.open()
	assert_true(menu._save.disabled)
	assert_eq(menu._save.focus_mode, Control.FOCUS_NONE, "keys skip it")
	assert_eq(_shown(menu), "", "opens with no save time")
	assert_true(menu._save_before_quit(), "quit goes ahead")
	assert_eq(_shown(menu), "", "no Saving")


func test_save_shows_saving_then_saved_then_fades() -> void:
	Save._slot = SLOT
	Save.delete_slot(SLOT)
	var menu = _add_menu()
	_open(menu)
	var pressed_at := Time.get_ticks_msec()
	_press(menu, "Save")
	assert_eq(_shown(menu), "Saving")
	assert_true(menu._status.is_processing(), "diamond spins")
	assert_false(_slot_written(), "waits for Saving to be drawn")
	assert_true(await wait_until(_slot_written, 1), "then saves")
	await wait_seconds(0.3)
	assert_eq(_shown(menu), "Saving", "Saving shows at least 0.5 s")
	var turned: float = menu._status._icon.rotation
	menu._status._diamond.get_parent().queue_sort()
	await wait_process_frames(1)
	assert_gt(menu._status._icon.rotation, turned, "layout never resets the spin")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Saved", 1), "then Saved")
	await wait_seconds(0.4)
	assert_false(menu._status.is_processing(), "diamond stopped")
	var quarters: float = menu._status._icon.rotation / (PI / 2)
	assert_almost_eq(quarters, roundf(quarters), 0.001, "diamond rests on a quarter turn")
	assert_eq(menu._status._icon.self_modulate.a, 1.0, "diamond lit")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "", 3), "then fades out")
	assert_gt(Time.get_ticks_msec() - pressed_at, 2300, "after holding Saved")
	assert_lt(Time.get_ticks_msec() - pressed_at, 3200, "shorter hold than the corner's")


func test_a_press_during_saving_is_ignored() -> void:
	Save._slot = SLOT
	Save.delete_slot(SLOT)
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	assert_true(await wait_until(_slot_written, 1))
	Save.delete_slot(SLOT)
	_press(menu, "Save")
	await wait_seconds(0.2)
	assert_eq(_shown(menu), "Saving")
	assert_false(_slot_written(), "no second save")


func test_presses_wait_until_the_message_fades() -> void:
	Save._slot = SLOT
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Saved", 2))
	Save.delete_slot(SLOT)
	_press(menu, "Save")
	assert_eq(_shown(menu), "Saved", "press as Saving turns to Saved does nothing")
	assert_true(await wait_until(func() -> bool: return menu._status.modulate.a < 1.0, 3), "fading")
	_press(menu, "Save")
	await wait_process_frames(3)
	assert_false(_slot_written(), "no save during Saved or the fade")
	assert_true(await wait_until(func() -> bool: return not menu._status.is_busy(), 2), "faded out")
	assert_eq(_shown(menu), "")
	_press(menu, "Save")
	assert_eq(_shown(menu), "Saving", "a press after it fades saves again")
	assert_true(await wait_until(_slot_written, 1))


func test_a_failed_save_says_so_until_a_save_works() -> void:
	Save._slot = SLOT
	_block_slot()
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Save failed", 2))
	assert_push_error("cannot open")
	assert_false(menu._status._diamond.visible, "text only")
	await wait_seconds(2.6)
	assert_eq(_shown(menu), "Save failed", "stays")
	_unblock_slot()
	_press(menu, "Save")
	assert_eq(_shown(menu), "Saving", "Save retries")
	assert_true(menu._status._diamond.visible)
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Saved", 2))
	assert_true(_slot_written())
	assert_true(await wait_until(func() -> bool: return not menu._status.is_busy(), 3), "Saved fades first")
	_block_slot()
	_press(menu, "Save")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Save failed", 2))
	assert_push_error("cannot open")
	menu.close()
	_open(menu)
	assert_eq(_shown(menu), "Save failed", "reopening shows it again")
	_unblock_slot()
	_press(menu, "Save")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Saved", 2))
	menu.close()
	menu.open()
	assert_eq(_shown(menu), "", "a good save clears it")


func test_a_failed_save_closed_before_it_shows_appears_on_reopen() -> void:
	Save._slot = SLOT
	_block_slot()
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	_key(KEY_ESCAPE)
	assert_false(menu.visible)
	assert_true(await wait_until(func() -> bool: return Save.last_save_failed, 1), "queued save ran and failed")
	assert_push_error("cannot open")
	_open(menu)
	assert_eq(_shown(menu), "Save failed", "missed failure shows")
	await wait_seconds(0.6)
	assert_eq(_shown(menu), "Save failed", "old Saving never replaces it")


func test_a_save_failing_elsewhere_while_open_shows_at_once() -> void:
	Save._slot = SLOT
	_block_slot()
	var menu = _add_menu()
	_open(menu)
	assert_false(Save.save_game())
	assert_push_error("cannot open")
	assert_eq(_shown(menu), "Save failed", "no need to reopen")
	_unblock_slot()
	assert_true(Save.save_game())
	menu.close()
	_open(menu)
	assert_eq(_shown(menu), "", "a save that works elsewhere clears it")


func test_a_save_failing_while_closed_shows_on_open() -> void:
	Save._slot = SLOT
	_block_slot()
	var menu = _add_menu()
	assert_false(Save.save_game())
	assert_push_error("cannot open")
	assert_eq(_shown(menu), "")
	_open(menu)
	assert_eq(_shown(menu), "Save failed")


func test_a_save_still_runs_when_the_menu_closes_and_reopening_hides_it() -> void:
	Save._slot = SLOT
	Save.delete_slot(SLOT)
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	_key(KEY_ESCAPE)
	assert_false(menu.visible)
	assert_true(await wait_until(_slot_written, 1), "queued save still runs")
	_open(menu)
	assert_eq(_shown(menu), "")
	assert_false(menu._status.is_processing(), "diamond stopped")
	await wait_seconds(0.8)
	assert_eq(_shown(menu), "", "old save never shows Saved")


func test_freeing_the_menu_drops_its_queued_save_quietly() -> void:
	Save._slot = SLOT
	var menu = _add_menu()
	_open(menu)
	_press(menu, "Save")
	menu.free()
	await wait_process_frames(3)
	assert_engine_error_count(0)


func test_the_diamond_turns_on_its_center_at_its_own_size() -> void:
	var menu = _add_menu()
	_open(menu)
	await wait_process_frames(1)
	assert_eq(menu._status._diamond.size, Vector2(14, 14))
	assert_eq(menu._status._icon.size, Vector2(14, 14))
	assert_eq(menu._status._icon.pivot_offset_ratio, Vector2(0.5, 0.5))
	assert_true(menu._status._icon.texture is DPITexture, "stays sharp when the window scales")
	assert_eq(menu._status.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_escape_opens_and_start_resumes() -> void:
	var menu = _add_menu()
	_key(KEY_ESCAPE)
	assert_true(menu.visible)
	assert_true(get_tree().paused)
	_key(KEY_ESCAPE, true, true)
	assert_true(menu.visible, "held Escape does not flicker")
	_tap(JOY_BUTTON_START)
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_escape_and_b_step_back_one_level() -> void:
	var menu = _add_menu()
	menu.open()
	_press(menu, "Settings")
	assert_true(menu._settings.visible)
	assert_false(menu._main.visible)
	DirAccess.remove_absolute(Settings.PATH)
	_tap(JOY_BUTTON_B)
	assert_false(menu._settings.visible, "B leaves settings")
	assert_true(FileAccess.file_exists(Settings.PATH), "settings written")
	assert_true(menu._main.visible)
	assert_true(menu.visible, "still paused")
	_key(KEY_ESCAPE)
	assert_false(menu.visible, "Escape on the main panel resumes")
	assert_false(get_tree().paused)


func test_start_resumes_from_settings_and_reopens_on_main() -> void:
	var menu = _add_menu()
	menu.open()
	_press(menu, "Settings")
	DirAccess.remove_absolute(Settings.PATH)
	_tap(JOY_BUTTON_START)
	assert_false(menu.visible)
	assert_false(menu._settings.visible, "settings closed with it")
	assert_true(FileAccess.file_exists(Settings.PATH), "settings written")
	assert_false(get_tree().paused)
	menu.open()
	assert_true(menu._main.visible, "reopens on the main panel")


func test_closing_the_window_in_settings_keeps_the_volumes() -> void:
	Save._slot = 0
	var before := Settings.get_volume("Music")
	var menu = _add_menu()
	menu.open()
	_press(menu, "Settings")
	menu._settings._slider("Music").value = 0.4
	DirAccess.remove_absolute(Settings.PATH)
	menu.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(FileAccess.file_exists(Settings.PATH), "pause menu leaves it to Settings")
	Settings.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(FileAccess.file_exists(Settings.PATH), "settings written")
	Settings.set_volume("Music", before)
	Settings.save()


func test_pause_does_nothing_during_a_dialogue_but_takes_escape() -> void:
	var menu = _add_menu()
	var probe: EscapeProbe = add_child_autofree(EscapeProbe.new())
	var options: Array[String] = ["OK"]
	Dialogue.show_dialogue("Hello", options)
	_key(KEY_ESCAPE)
	assert_false(menu.visible)
	assert_true(get_tree().paused, "only the dialogue's own pause")
	assert_eq(probe.escapes, 0, "Escape never reaches the game")


func test_escape_still_closes_the_bag() -> void:
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	var menu = _add_menu()
	bag.open()
	_key(KEY_ESCAPE)
	assert_false(bag.visible, "bag closed")
	assert_false(menu.visible, "pause menu stayed shut")
	assert_false(get_tree().paused, "game unfrozen")


func test_resume_fires_on_release_not_press() -> void:
	var menu = _add_menu()
	menu.open()
	menu.get_node("Screen/Main/Buttons/Resume").grab_focus()
	_key(KEY_SPACE)
	assert_true(menu.visible, "press alone keeps the menu open")
	_key(KEY_SPACE, false)
	assert_false(menu.visible, "release resumes")


func test_first_key_highlights_resume_and_mouse_clears_it() -> void:
	var menu = _add_menu()
	menu.open()
	var resume: Button = menu.get_node("Screen/Main/Buttons/Resume")
	_key(KEY_DOWN)
	assert_true(resume.has_focus(), "first key highlights the top button")
	_mouse_motion(Vector2.ZERO)
	assert_true(resume.has_focus(), "no movement keeps it")
	_mouse_motion(Vector2(4, 0))
	assert_false(resume.has_focus(), "real movement clears it")


func test_losing_focus_opens_the_menu_once_the_message_returns() -> void:
	var menu = _add_menu()
	assert_false(menu._debugger, "check.ps1 runs without the editor")
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(menu.visible, "waits until the OS message returns")
	await _frames(1)
	assert_true(menu.visible)
	assert_true(get_tree().paused)


func test_losing_focus_does_nothing_in_editor_runs() -> void:
	var menu = _add_menu()
	menu._debugger = true
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_process_frames(2)
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_losing_focus_does_nothing_during_a_dialogue() -> void:
	var menu = _add_menu()
	var options: Array[String] = ["OK"]
	Dialogue.show_dialogue("Hello", options)
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(menu.visible)
	assert_true(get_tree().paused, "only the dialogue's own pause")


func test_losing_focus_leaves_the_bag_open() -> void:
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	var menu = _add_menu()
	bag.open()
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	assert_true(bag.visible, "bag still open")
	assert_false(menu.visible, "pause menu stayed shut")
	bag.close()


func test_losing_focus_with_the_menu_open_keeps_its_screen() -> void:
	var menu = _add_menu()
	menu.open()
	_press(menu, "Settings")
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	assert_true(menu.visible)
	assert_true(menu._settings.visible, "still on settings")


func test_the_click_that_brings_focus_back_presses_nothing() -> void:
	var menu = _add_menu()
	menu.open()
	await _frames(1)
	var resume: Button = menu.get_node("Screen/Main/Buttons/Resume")
	_click(resume)
	assert_false(menu.visible, "a normal click presses Resume")
	menu.open()
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_click(resume)
	assert_true(menu.visible, "refocusing click only refocuses")
	await _frames(3)
	_click(resume)
	assert_false(menu.visible, "a later click presses Resume")


func test_save_and_window_close_write_the_slot_in_game() -> void:
	var menu = await _start_game()
	_key(KEY_ESCAPE)
	assert_true(menu.visible, "opens in game")
	get_tree().paused = false
	assert_false(menu._save.disabled, "slot open, so Save works")
	Save.delete_slot(SLOT)
	_press(menu, "Save")
	assert_true(await wait_until(_slot_written, 1), "Save wrote the slot")
	menu.close()
	Save.delete_slot(SLOT)
	menu.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(Save.slot_exists(SLOT), "closing the window saved")
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func test_quit_to_title_saves_and_keeps_continue_on_the_slot() -> void:
	var menu = await _start_game()
	Dialogue.show_prompt("Talk")
	menu.open()
	Save.delete_slot(SLOT)
	_press(menu, "QuitToTitle")
	assert_eq(_shown(menu), "", "no Saving flash")
	assert_true(await wait_until(_scene_is(TITLE_PATH), 10), "title screen opened")
	assert_false(get_tree().paused)
	assert_true(Save.slot_exists(SLOT), "quitting saved")
	assert_eq(Save.last_slot(), SLOT, "Continue points at the same slot")
	assert_false(Dialogue.prompt_panel.visible, "prompt left with the game")
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func test_a_quit_during_saved_still_saves_at_once() -> void:
	var menu = await _start_game()
	_open(menu)
	_press(menu, "Save")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Saved", 2))
	Save.delete_slot(SLOT)
	_press(menu, "QuitToTitle")
	assert_true(_slot_written(), "quit saved though Saved shows")
	assert_true(await wait_until(_scene_is(TITLE_PATH), 10), "title screen opened")
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func _quit_by_key(menu: Node) -> void:
	menu.get_node("Screen/Main/Buttons/QuitToTitle").grab_focus()
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = pressed
		Input.parse_input_event(key)


func test_a_quit_right_after_save_keeps_the_players_spot() -> void:
	var menu = await _start_game()
	_open(menu)
	var player: Node3D = Save._systems["player"]
	player.global_position += Vector3(0, 10, 0)
	var spot := player.global_position
	_press(menu, "Save")
	_quit_by_key(menu)
	assert_true(await wait_until(_scene_is(TITLE_PATH), 10), "title screen opened")
	var data = JSON.parse_string(FileAccess.get_file_as_string(Save.slot_path(SLOT)))
	var saved: Array = data["systems"]["player"]["position"]
	assert_lt(Vector3(saved[0], saved[1], saved[2]).distance_to(spot), 1.0, "saved where the player stood")
	assert_engine_error_count(0)
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func test_shaders_still_being_built_never_freeze_the_way_to_the_title() -> void:
	var menu = await _start_game()
	_open(menu)
	var slow := WorkerThreadPool.add_task(func() -> void: OS.delay_msec(900))
	Save.delete_slot(SLOT)
	_press(menu, "QuitToTitle")
	assert_true(_slot_written(), "saved first")
	var frames := 0
	while menu.is_inside_tree() and menu._leaving:
		frames += 1
		await get_tree().process_frame
	assert_gt(frames, 5, "the picture goes on")
	assert_true(WorkerThreadPool.is_task_completed(slow))
	WorkerThreadPool.wait_for_task_completion(slow)
	assert_true(await wait_until(_scene_is(TITLE_PATH), 10), "title screen opened")
	assert_false(get_viewport().gui_disable_input)
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func test_a_failed_quit_save_stays_in_game() -> void:
	var menu = await _start_game()
	_open(menu)
	Save.delete_slot(SLOT)
	_press(menu, "Save")
	assert_true(await wait_until(_slot_written, 1))
	_block_slot()
	_press(menu, "QuitToTitle")
	assert_true(await wait_until(func() -> bool: return _shown(menu) == "Save failed", 2))
	assert_push_error("cannot open")
	await wait_seconds(0.6)
	assert_eq(_shown(menu), "Save failed", "earlier Save never turns it to Saved")
	assert_true(_scene_is(Save.GAME_SCENE).call(), "still in game")
	_key(KEY_ESCAPE)
	assert_false(menu.visible, "Escape works again")
	menu.open()
	assert_eq(_shown(menu), "Save failed", "reopening still says so")
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func _open_controls(menu: Node) -> void:
	menu.open()
	_press(menu, "Settings")
	(menu._settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()


func test_escape_and_b_step_back_through_controls() -> void:
	var menu = _add_menu()
	_open_controls(menu)
	assert_true(menu._settings._controls.visible)
	_key(KEY_ESCAPE)
	assert_false(menu._settings._controls.visible, "Escape leaves controls")
	assert_true(menu._settings.visible, "back in settings")
	assert_true(menu.visible)
	(menu._settings.get_node("Column/Buttons/Controls") as Button).pressed.emit()
	_tap(JOY_BUTTON_B)
	assert_false(menu._settings._controls.visible, "B leaves controls")
	assert_true(menu._settings.visible)
	_tap(JOY_BUTTON_B)
	assert_false(menu._settings.visible, "B leaves settings")
	assert_true(menu._main.visible)


func test_start_resumes_from_controls_and_reopens_on_main() -> void:
	var menu = _add_menu()
	_open_controls(menu)
	_tap(JOY_BUTTON_START)
	assert_false(menu.visible)
	assert_false(menu._settings._controls.visible, "controls closed with it")
	assert_false(get_tree().paused)
	menu.open()
	assert_true(menu._main.visible, "reopens on the main panel")
	_press(menu, "Settings")
	assert_true(menu._settings._column.visible, "settings reopen on their own rows")


func test_pad_start_pauses_and_lb_opens_the_bag() -> void:
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	var menu = _add_menu()
	_tap(JOY_BUTTON_START)
	assert_true(menu.visible, "Start pauses")
	assert_false(bag.visible, "bag stays shut")
	menu.close()
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	assert_true(bag.visible, "LB opens the bag")
	assert_false(menu.visible, "pause menu stays shut")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	assert_false(bag.visible, "LB closes the bag")
	assert_false(get_tree().paused)


func test_pause_menu_shows_the_version() -> void:
	var menu = _add_menu()
	_open(menu)
	await wait_process_frames(1)
	var label: Label = menu.get_node("Screen/Version")
	assert_eq(label.text, "v1.0.1")
	assert_true(label.is_visible_in_tree())
	assert_true(get_viewport().get_visible_rect().encloses(label.get_global_rect()), "on screen")
