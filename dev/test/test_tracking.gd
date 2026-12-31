extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const SCREEN_SCENE := preload("res://systems/missions/mission_screen.tscn")
const MAIN := &"field_work"
const SIDE := &"kairis_flower"
const BOTH := {"active": ["field_work", "kairis_flower"], "done": ["where_am_i", "seek_the_elder", "lost_kairi"]}

var _missions: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state({})


func before_each() -> void:
	Missions.load_state(BOTH)


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


func _reload() -> void:
	Missions.load_state(JSON.parse_string(JSON.stringify(Missions.save_state())))


func _tracker() -> Control:
	var hud: Node = add_child_autofree(HUD_SCENE.instantiate())
	await wait_process_frames(3)
	return hud.get_node(^"MissionTracker")


func test_untrack_then_track_again() -> void:
	watch_signals(Missions)
	assert_eq(Missions.tracked(), MAIN)
	Missions.untrack()
	assert_eq(Missions.tracked(), &"")
	Missions.untrack()
	assert_signal_emit_count(Missions, "tracked_changed", 1)
	Missions.track(MAIN)
	assert_eq(Missions.tracked(), MAIN)
	Missions.untrack()
	Missions.track(MAIN)
	assert_eq(Missions.tracked(), MAIN, "the same one again")
	Missions.untrack()
	Missions.track(SIDE)
	assert_eq(Missions.tracked(), SIDE)
	assert_signal_emit_count(Missions, "tracked_changed", 6)


func test_progress_never_brings_an_untracked_mission_back() -> void:
	Missions.load_state({"active": ["shore_pests"], "done": BOTH["done"]})
	Missions.untrack()
	Missions.defeated(&"akaname")
	assert_eq(Missions.progress(&"shore_pests"), 1)
	assert_eq(Missions.tracked(), &"")


func test_a_new_main_mission_is_tracked() -> void:
	Missions.untrack()
	Missions.talked_to(&"farmer")
	assert_true(Missions.is_done(MAIN))
	assert_eq(Missions.tracked(), &"shore_pests", "after untracking")
	Missions.track(SIDE)
	Missions.start(&"sticky_situation")
	assert_eq(Missions.tracked(), &"sticky_situation", "ahead of a picked side mission")
	assert_eq(Missions.active()[0], SIDE)


func test_a_new_side_mission_changes_nothing() -> void:
	Missions.load_state({"active": ["field_work"], "done": BOTH["done"]})
	Missions.start(SIDE)
	assert_eq(Missions.tracked(), MAIN)
	Missions.load_state({"active": ["field_work"], "done": BOTH["done"]})
	Missions.untrack()
	Missions.start(SIDE)
	assert_true(SIDE in Missions.active())
	assert_eq(Missions.tracked(), &"")


func test_saved_and_loaded() -> void:
	Missions.untrack()
	_reload()
	assert_eq(Missions.tracked(), &"")
	Missions.track(SIDE)
	_reload()
	assert_eq(Missions.tracked(), SIDE)
	Missions.untrack()
	Missions.load_state({})
	assert_eq(Missions.tracked(), Missions.FIRST_MISSION, "New Game tracks the first mission")


func test_old_saves_track_as_before() -> void:
	for case: Array in [
		["", ["kairis_flower", "field_work", "sticky_situation"], MAIN, "oldest main mission"],
		["", ["kairis_flower", "smithing_cube"], SIDE, "oldest side mission"],
		["kairis_flower", ["field_work", "kairis_flower"], SIDE, "the picked one"],
		["lost_kairi", ["kairis_flower", "field_work"], MAIN, "a finished pick"],
		["", [], &"", "nothing active"],
	]:
		Missions.load_state({"active": case[1], "done": BOTH["done"].slice(0, 2), "steps": {}, "retrying": [], "tracked": case[0]})
		assert_eq(Missions.tracked(), case[2], case[3])
	Missions.load_state({"active": ["field_work"], "done": ["splinter"], "tracked": ""})
	assert_true(&"find_joen" in Missions.active(), "a mission added after this save starts on load")
	assert_eq(Missions.tracked(), MAIN, "without taking over")


func test_the_corner_tracker_slides_out_and_back() -> void:
	var tracker := await _tracker()
	var title: Label = tracker.get_node(^"Lines/Title")
	var header: Label = tracker.get_node(^"Lines/Header/Label")
	var lines: Control = tracker.get_node(^"Lines")
	assert_true(await wait_until(func() -> bool: return tracker.visible and lines.position.x == 0.0, 2.0))
	assert_eq(title.text, Missions.get_mission(MAIN).title)
	Missions.untrack()
	await wait_seconds(0.15)
	assert_true(tracker.visible, "still sliding out")
	assert_gt(lines.position.x, 0.0)
	assert_ne(header.text, "Mission Complete")
	assert_true(await wait_until(func() -> bool: return not tracker.visible, 1.0), "gone")
	Inventory.changed.emit()
	Missions.changed.emit()
	await wait_seconds(0.3)
	assert_false(tracker.visible, "and stays gone")
	Missions.track(MAIN)
	await wait_seconds(0.7)
	assert_true(tracker.visible)
	assert_eq(header.text, "Current Mission", "not announced as new")
	assert_eq(lines.position.x, 0.0)
	assert_eq(lines.modulate.a, 1.0)
	Missions.untrack()
	await wait_process_frames(4)
	Missions.track(SIDE)
	await wait_seconds(0.8)
	assert_true(tracker.visible, "changed mid-slide")
	assert_eq(title.text, Missions.get_mission(SIDE).title)
	assert_eq(lines.position.x, 0.0)


func test_a_new_main_mission_slides_in_as_new() -> void:
	Missions.untrack()
	var tracker := await _tracker()
	assert_false(tracker.visible, "nothing tracked at load")
	Missions.talked_to(&"farmer")
	await wait_seconds(0.7)
	assert_true(tracker.visible)
	assert_eq((tracker.get_node(^"Lines/Header/Label") as Label).text, "New Mission")
	assert_eq((tracker.get_node(^"Lines/Title") as Label).text, Missions.get_mission(&"shore_pests").title)


func _open_screen() -> CanvasLayer:
	var screen: CanvasLayer = add_child_autofree(SCREEN_SCENE.instantiate())
	screen.open()
	await _frames(4)
	return screen


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)
	await _frames(2)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		get_viewport().push_input(event)
	await _frames(2)


func _click(control: Control) -> void:
	var cover: CanvasLayer = get_tree().root.find_child("GutLayer", true, false)
	if cover != null:
		cover.hide()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		get_viewport().push_input(event, true)
	if cover != null:
		cover.show()
	await _frames(2)


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_clicking_a_mission_only_shows_it() -> void:
	var screen := await _open_screen()
	var button: Button = screen._track
	assert_eq(screen._selected, MAIN, "opens on the tracked one")
	assert_false(screen._rows[MAIN].visible, "no card for the one shown large")
	assert_eq(button.text, "Untrack")
	assert_string_ends_with(screen._status.text, "Tracking")
	assert_eq(screen._others_title.text, "Side missions")
	await _click(screen._rows[SIDE])
	assert_eq(screen._name.text, Missions.get_mission(SIDE).title)
	assert_false(screen._rows[SIDE].visible)
	assert_true(screen._rows[MAIN].visible, "swapped places")
	assert_eq(screen._others_title.text, "Other missions", "the main one is no side mission")
	assert_eq(Missions.tracked(), MAIN)
	assert_true(screen._rows[MAIN].tracked)
	assert_eq(button.text, "Track")
	assert_string_ends_with(screen._status.text, "In progress")
	await _click(screen._rows[&"lost_kairi"])
	assert_true(screen._rows[&"lost_kairi"].selected)
	assert_false(button.visible, "nothing to track on a finished one")
	assert_eq(Missions.tracked(), MAIN)
	await _click(screen._rows[MAIN])
	assert_true(button.visible)
	assert_false(screen._rows[&"lost_kairi"].selected)
	assert_eq(Missions.tracked(), MAIN)
	screen.close()


func test_clicking_the_button_tracks_one_at_a_time() -> void:
	var screen := await _open_screen()
	await _click(screen._rows[SIDE])
	await _click(screen._track)
	assert_eq(Missions.tracked(), SIDE)
	assert_eq(screen._selected, SIDE)
	assert_false(screen._rows[MAIN].tracked, "replaced")
	assert_eq(screen._track.text, "Untrack")
	await _click(screen._track)
	assert_eq(Missions.tracked(), &"")
	assert_eq(screen._selected, SIDE, "still the one shown")
	assert_false(screen._rows[MAIN].tracked)
	assert_eq(screen._track.text, "Track")
	screen.close()
	await _frames(1)
	screen.open()
	assert_eq(screen._selected, MAIN, "first active one when none is tracked")
	screen.close()
	await _frames(1)
	Missions.track(SIDE)
	screen.open()
	assert_eq(screen._selected, SIDE)
	screen.close()


func test_keys_reach_everything_and_come_back() -> void:
	var screen := await _open_screen()
	await _press(KEY_DOWN)
	assert_eq(_focused(), screen._track, "first press lights the button of the one shown")
	for key: Key in [KEY_UP, KEY_LEFT, KEY_RIGHT]:
		await _press(key)
		assert_eq(_focused(), screen._track)
	await _press(KEY_DOWN)
	assert_eq(_focused(), screen._rows[SIDE])
	assert_eq(screen._selected, MAIN, "passing over a card shows nothing yet")
	await _press(KEY_ENTER)
	assert_eq(screen._selected, SIDE)
	assert_eq(_focused(), screen._track, "Enter goes on to the button")
	assert_eq(Missions.tracked(), MAIN, "without pressing it")
	await _press(KEY_ENTER)
	assert_eq(Missions.tracked(), SIDE)
	assert_eq(_focused(), screen._track)
	await _press(KEY_DOWN)
	assert_eq(_focused(), screen._rows[MAIN])
	await _press(KEY_RIGHT)
	assert_eq(_focused(), screen._rows[&"lost_kairi"])
	await _press(KEY_ENTER)
	assert_eq(screen._selected, &"lost_kairi")
	for key: Key in [KEY_RIGHT, KEY_UP]:
		await _press(key)
		assert_eq(_focused(), screen._rows[&"lost_kairi"], "no button to go to")
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	assert_eq(_focused(), screen._rows[&"where_am_i"])
	await _press(KEY_DOWN)
	assert_eq(_focused(), screen._rows[&"where_am_i"], "end of the list")
	await _press(KEY_LEFT)
	assert_true(_focused() in [screen._rows[MAIN], screen._rows[SIDE]], "back to the cards")
	assert_eq(Missions.tracked(), SIDE)
	screen.close()


func test_gamepad_tracks_and_untracks() -> void:
	var screen := await _open_screen()
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(_focused(), screen._rows[SIDE])
	await _pad(JOY_BUTTON_A)
	assert_eq(_focused(), screen._track)
	assert_eq(Missions.tracked(), MAIN)
	await _pad(JOY_BUTTON_A)
	assert_eq(Missions.tracked(), SIDE)
	await _pad(JOY_BUTTON_A)
	assert_eq(Missions.tracked(), &"")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(_focused(), screen._rows[MAIN])
	await _pad(JOY_BUTTON_B)
	assert_false(screen.visible)


func test_every_card_and_finished_mission_can_be_reached_with_keys() -> void:
	var ids: Array = Missions._MISSIONS.map(func(mission: MissionData) -> String: return String(mission.id))
	for split: int in [ids.size(), 5, 3, 0]:
		Missions._active.assign(ids.slice(0, split))
		Missions._done.assign(ids.slice(split))
		Missions._step.clear()
		for id: String in ids.slice(0, split):
			Missions._step[StringName(id)] = 0
		var screen := await _open_screen()
		var found := {}
		var open: Array[Control] = [screen._track if screen._track.visible else screen._rows[screen._selected]]
		while not open.is_empty():
			var at: Control = open.pop_back()
			if found.has(at):
				continue
			found[at] = true
			assert_true(at.is_visible_in_tree())
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				open.append(at.get_node(at.get_focus_neighbor(side)))
		for id: StringName in screen._rows:
			assert_true(found.has(screen._rows[id]) or not screen._rows[id].visible, "%s of %d active" % [id, split])
		var last: Control = screen._rows[StringName(ids[split - 1] if split > 0 else ids[0])]
		if last.visible:
			last.grab_focus()
			await _frames(3)
			var scroll: ScrollContainer = screen._card_scroll if split > 0 else screen._done_scroll
			assert_true(scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()), "scrolled into view, %d active" % split)
		screen.close()
		screen.free()
		await _frames(1)


func test_no_missions_no_button() -> void:
	Missions._active.clear()
	Missions._done.clear()
	var screen := await _open_screen()
	assert_false(screen._track.visible)
	await _press(KEY_ENTER)
	assert_true(screen.visible)
	screen.close()


func test_the_tracker_makes_one_clean_change_from_the_mission_screen() -> void:
	var tracker := await _tracker()
	var lines: Control = tracker.get_node(^"Lines")
	var title: Label = tracker.get_node(^"Lines/Title")
	assert_true(await wait_until(func() -> bool: return tracker.visible and lines.position.x == 0.0, 2.0))
	await wait_seconds(0.7)
	var screen := await _open_screen()
	assert_eq(tracker.modulate.a, 0.0, "hidden behind the screen, never blurred")
	await _click(screen._rows[SIDE])
	await _click(screen._track)
	assert_eq(Missions.tracked(), SIDE)
	assert_eq(tracker.modulate.a, 0.0)
	screen.close()
	var looks := {}
	var end := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < end:
		looks[[title.text, tracker.visible, tracker.modulate.a, lines.modulate.a, lines.position.x]] = true
		await get_tree().process_frame
	assert_eq(looks.keys(), [[Missions.get_mission(SIDE).title, true, 1.0, 1.0, 0.0]], "one steady look from the first frame")


func test_untracking_in_the_mission_screen_leaves_an_empty_corner() -> void:
	var tracker := await _tracker()
	var screen := await _open_screen()
	await _click(screen._track)
	assert_eq(Missions.tracked(), &"")
	screen.close()
	for i in 5:
		assert_false(tracker.visible)
		await get_tree().process_frame
	screen.open()
	await _frames(4)
	await _click(screen._track)
	screen.close()
	assert_true(tracker.visible)
	assert_eq(tracker.modulate.a, 1.0)
	assert_eq((tracker.get_node(^"Lines") as Control).modulate.a, 1.0)
