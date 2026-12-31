extends GutTest


const SLOT := 3
const Fixtures := preload("res://dev/test/fixtures.gd")


class FinishProbe extends Node:
	func save_state() -> Dictionary:
		Missions._done.append(&"where_am_i")
		Missions.changed.emit()
		return {}

	func load_state(_data: Dictionary) -> void:
		pass


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func after_each() -> void:
	Save._wait_for_write()
	get_tree().paused = false
	Dialogue.hide_dialogue()
	if _in_game():
		await _leave_game()
	_unblock_slot()
	Save._slot = 0
	Save._failed = false


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Inventory.load_state({})
	Money.set_balance(0)


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _start_game() -> Node:
	assert_true(Save.start_new_game(SLOT))
	Save.play_opening = false
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game scene opened")
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 5), "mission popup shown")
	assert_false(Dialogue.active, "no box to press away")
	Fixtures.close_popup()
	var autosave := get_tree().current_scene.get_node("Autosave")
	assert_true(await wait_until(func() -> bool: return autosave._player.is_on_floor(), 3), "player landed")
	return autosave


func _leave_game() -> void:
	get_tree().unload_current_scene()
	await wait_process_frames(1)


func _play(autosave: Node, seconds: float) -> void:
	autosave._process(seconds)


func _shop() -> Node:
	return get_tree().get_first_node_in_group("shop")


func _shown(autosave: Node) -> String:
	var status: SaveStatus = autosave._status
	if status.modulate.a == 0.0:
		return ""
	if status._saving_text.modulate.a == 1.0:
		return "Saving"
	return status._result_text.text


func _slot_written() -> bool:
	return Save.slot_exists(SLOT)


func _block_slot() -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.slot_path(SLOT))


func _unblock_slot() -> void:
	if DirAccess.dir_exists_absolute(Save.slot_path(SLOT)):
		DirAccess.remove_absolute(Save.slot_path(SLOT))


func test_five_minutes_of_play_saves_in_the_corner() -> void:
	var autosave = await _start_game()
	assert_true(Save.save_game(), "clock starts from a save")
	Save.delete_slot(SLOT)
	_play(autosave, autosave.INTERVAL - 1.0)
	assert_eq(_shown(autosave), "", "not yet")
	_play(autosave, 1.0)
	assert_eq(_shown(autosave), "Saving")
	assert_false(_slot_written(), "waits for Saving to be drawn")
	assert_true(await wait_until(_slot_written, 1), "then saves")
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "Saved", 2), "then Saved")
	assert_false(autosave._wanted, "nothing left asking, so no second save 30 s later")
	await wait_seconds(2.5)
	assert_eq(_shown(autosave), "Saved", "holds about 3 s, so a glance mid-play catches it")
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "", 2), "then fades out")
	await _leave_game()


func test_paused_time_never_counts() -> void:
	var autosave = await _start_game()
	get_tree().paused = true
	assert_false(autosave.can_process(), "clocks stop under menus, bag, and shop")
	get_tree().paused = false
	await _leave_game()


func test_a_shop_visit_saves_once_thirty_seconds_after_the_last_save() -> void:
	var autosave = await _start_game()
	assert_true(Save.save_game())
	Save.delete_slot(SLOT)
	_shop().closed.emit()
	_play(autosave, autosave.GAP - 1.0)
	assert_eq(_shown(autosave), "", "a visit right after a Save waits")
	_play(autosave, 1.0)
	assert_eq(_shown(autosave), "Saving")
	assert_true(await wait_until(_slot_written, 1))
	assert_false(autosave._wanted, "once")
	await _leave_game()


func test_a_finished_mission_asks_for_a_save() -> void:
	var autosave = await _start_game()
	assert_false(autosave._wanted)
	Missions._done.append(&"where_am_i")
	Missions.changed.emit()
	assert_true(autosave._wanted)
	Missions._done.erase(&"where_am_i")
	await _leave_game()


func test_a_mission_finished_during_the_save_still_asks() -> void:
	var autosave = await _start_game()
	var probe := FinishProbe.new()
	add_child_autofree(probe)
	Save.register("finish", probe)
	autosave._ask()
	_play(autosave, autosave.GAP)
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "Saved", 2), "saved")
	assert_true(autosave._wanted, "asked again, since that save may not hold the finish")
	Missions._done.erase(&"where_am_i")
	await _leave_game()


func test_continue_with_finished_missions_does_not_ask() -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": Save.SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"systems": {"missions": {"active": [], "done": ["where_am_i"], "steps": {}}},
	}))
	file.close()
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game scene opened")
	await get_tree().process_frame
	await get_tree().process_frame
	var autosave := get_tree().current_scene.get_node("Autosave")
	assert_eq(Missions.done().size(), 1, "slot loaded")
	assert_false(autosave._wanted, "loading is not a finish")
	assert_eq(autosave._missions_done, 1, "counted after the load")
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 5), "next mission popup shown")
	Fixtures.close_popup()
	await _leave_game()


func test_mid_air_holds_a_save_until_landing() -> void:
	var autosave = await _start_game()
	var player: Player = autosave._player
	Save.delete_slot(SLOT)
	player.global_position += Vector3(0, 10, 0)
	await wait_physics_frames(2)
	assert_false(player.is_on_floor(), "in the air")
	autosave._ask()
	_play(autosave, autosave.GAP)
	assert_eq(_shown(autosave), "", "held mid-air, so a load never starts in a fall")
	assert_true(await wait_until(func() -> bool: return player.is_on_floor(), 5), "landed")
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "Saving", 1), "saves once landed")
	assert_true(await wait_until(_slot_written, 1))
	await _leave_game()


func test_a_fight_or_death_never_holds_a_save() -> void:
	var autosave = await _start_game()
	var player: Player = autosave._player
	var health := player.stats.current_health
	player.stats.damaged.emit(1.0)
	player.hitbox.hit_landed.emit(Vector3.FORWARD, false)
	player.stats.set_current(0.0, player.stats.current_stamina)
	Save.delete_slot(SLOT)
	autosave._ask()
	_play(autosave, autosave.GAP)
	assert_eq(_shown(autosave), "Saving", "only the ground counts")
	assert_true(await wait_until(_slot_written, 1))
	player.stats.set_current(health, player.stats.current_stamina)
	await _leave_game()


func test_a_save_elsewhere_restarts_the_clock_and_drops_a_waiting_ask() -> void:
	var autosave = await _start_game()
	_shop().closed.emit()
	assert_true(autosave._wanted)
	assert_true(Save.save_game(), "Save in the pause menu")
	assert_false(autosave._wanted, "that save already holds everything")
	_play(autosave, autosave.INTERVAL - 1.0)
	assert_eq(_shown(autosave), "", "five minutes count from that save")
	await _leave_game()


func test_a_failed_autosave_holds_save_failed_and_retries_thirty_seconds_later() -> void:
	var autosave = await _start_game()
	_block_slot()
	autosave._ask()
	_play(autosave, autosave.GAP)
	assert_eq(_shown(autosave), "Saving")
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "Save failed", 2))
	assert_push_error("cannot open")
	assert_false(autosave._status._diamond.visible, "text only")
	await wait_seconds(2.6)
	assert_eq(_shown(autosave), "Save failed", "held, not faded")
	_play(autosave, autosave.GAP - 5.0)
	assert_eq(_shown(autosave), "Save failed", "no retry before 30 s")
	_unblock_slot()
	_play(autosave, 5.0)
	assert_eq(_shown(autosave), "Saving", "retried")
	assert_true(await wait_until(func() -> bool: return _shown(autosave) == "Saved", 2))
	assert_true(_slot_written())
	assert_false(Save.last_save_failed)
	await _leave_game()


func test_saves_elsewhere_show_their_failure_here_and_clear_it() -> void:
	var autosave = await _start_game()
	_block_slot()
	assert_false(Save.save_game(), "Save in the pause menu")
	assert_push_error("cannot open")
	assert_eq(_shown(autosave), "Save failed", "shows in the corner too")
	assert_true(autosave._wanted, "and retries later")
	_unblock_slot()
	assert_true(Save.save_game())
	assert_eq(_shown(autosave), "", "a save that works clears it")
	assert_false(autosave._wanted)
	await _leave_game()


func test_leaving_between_saving_and_the_save_skips_it() -> void:
	var autosave = await _start_game()
	Save.delete_slot(SLOT)
	autosave._ask()
	_play(autosave, autosave.GAP)
	assert_eq(_shown(autosave), "Saving")
	var scene := get_tree().current_scene
	scene.get_parent().remove_child(scene)
	await wait_process_frames(3)
	assert_false(_slot_written(), "no save without the game scene")
	scene.free()
	await wait_process_frames(1)


func test_nothing_happens_without_a_slot() -> void:
	var autosave = await _start_game()
	Save._slot = 0
	_play(autosave, autosave.INTERVAL)
	assert_eq(_shown(autosave), "")
	Save._slot = SLOT
	await _leave_game()


func test_the_corner_sits_bottom_right_on_a_dark_box() -> void:
	var autosave = await _start_game()
	var status: SaveStatus = autosave._status
	assert_eq(autosave.layer, 1, "under dialogue and menus")
	autosave._ask()
	_play(autosave, autosave.GAP)
	await wait_process_frames(1)
	var screen := status.get_viewport_rect().size
	var box := status.get_global_rect()
	assert_almost_eq(box.end.x, screen.x - 20.0, 0.5, "20 px from the right, in line with the tracker")
	assert_almost_eq(box.end.y, screen.y - 16.0, 0.5, "16 px from the bottom, in line with the bars")
	var panel := status.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_not_null(panel, "dark box")
	assert_almost_eq(panel.bg_color.a, 0.55, 0.001)
	status.show_failed()
	await wait_process_frames(1)
	assert_almost_eq(status.get_global_rect().end.x, box.end.x, 0.5, "Save failed keeps the right edge")
	await _leave_game()
