extends GutTest


const BACKUP_SLOT := 3
const Fixtures := preload("res://dev/test/fixtures.gd")


class Probe extends Node:
	var got: Dictionary = {"unset": true}

	func save_state() -> Dictionary:
		return {"n": 7}

	func load_state(data: Dictionary) -> void:
		got = data


class SlowProbe extends Node:
	func save_state() -> Dictionary:
		OS.delay_msec(30)
		return {}

	func load_state(_data: Dictionary) -> void:
		pass


var _reports: Array[bool] = []
var _report_threads: Array[int] = []


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	for slot in range(1, Save.SLOT_COUNT + 1):
		Save.delete_slot(slot)
	Money.set_balance(0)


func before_each() -> void:
	_clear_backup_slot()
	_reports.clear()
	_report_threads.clear()
	Save.saved.connect(_record)


func after_each() -> void:
	Save.saved.disconnect(_record)
	_clear_backup_slot()


func after_all() -> void:
	Money.set_balance(0)
	Inventory.load_state({})
	Save._slot = 0


func _clear_backup_slot() -> void:
	Save.delete_slot(BACKUP_SLOT)
	for path in [Save.slot_path(BACKUP_SLOT), Save.backup_path(BACKUP_SLOT)]:
		if DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)


func _write_save(path: String, balance: int, age_sec: int) -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": Save.SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()) - age_sec,
		"systems": {"money": {"balance": balance}},
	}))
	file.close()


func _write_broken(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("not json")
	file.close()


func _balance_in(path: String) -> int:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		return -1
	return int(data["systems"]["money"]["balance"])


func _save_backup_slot(balance: int) -> bool:
	Save._slot = BACKUP_SLOT
	Money.set_balance(balance)
	return Save.save_game()


func _enter_game() -> void:
	var entered := func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == Save.GAME_SCENE and not Save.is_loading()
	assert_true(await Fixtures.wait_for(get_tree(), entered, 60), "game scene opened")
	if Dialogue.active:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		get_viewport().push_input(key)
	get_tree().unload_current_scene()
	await get_tree().process_frame


func _file_text(slot: int) -> String:
	return FileAccess.get_file_as_string(Save.slot_path(slot))


func _record(ok: bool) -> void:
	_reports.append(ok)
	_report_threads.append(OS.get_thread_caller_id())


func _wait_for_report() -> void:
	assert_true(await wait_until(func() -> bool: return not _reports.is_empty(), 2), "write reported")


func _save_backup_slot_in_background(balance: int) -> bool:
	Save._slot = BACKUP_SLOT
	Money.set_balance(balance)
	return Save.save_in_background()


func test_a_clean_folder_has_no_slots() -> void:
	assert_false(Save.has_any_slot())
	assert_eq(Save.last_slot(), 0)


func test_save_game_needs_an_active_slot() -> void:
	assert_false(Save.save_game())
	assert_push_error("no active slot")


func test_start_slot_without_a_file_fails() -> void:
	assert_false(Save.start_slot(2))


func test_out_of_range_slot_rejected() -> void:
	assert_false(Save.start_slot(9))
	assert_push_error("slot 9 is outside 1..3")


func test_new_game_resets_systems_and_writes_the_slot() -> void:
	Money.add(37)
	var probe := Probe.new()
	add_child_autofree(probe)
	Save.register("probe", probe)
	assert_true(Save.start_new_game(2))
	assert_true(Save.play_opening, "new game plays the opening")
	Save.play_opening = false
	assert_eq(Money.balance, Money.START_BALANCE)
	assert_eq(probe.got, {})
	assert_eq(Save.active_slot, 2)
	assert_true(Save.slot_exists(2))
	assert_eq(Save.last_slot(), 2)
	assert_almost_eq(Save.slot_saved_at(2), int(Time.get_unix_time_from_system()), 5)
	await _enter_game()


func test_save_and_load_round_trip() -> void:
	Money.set_balance(250)
	assert_true(Save.save_game())
	assert_string_contains(_file_text(2), "\"money\"")
	Money.set_balance(0)
	assert_true(Save.load_game())
	assert_eq(Money.balance, 250)


func test_freed_system_is_dropped_and_its_id_reusable() -> void:
	var probe := Probe.new()
	add_child(probe)
	Save.register("probe", probe)
	assert_true(Save.save_game())
	assert_string_contains(_file_text(2), "\"probe\"")
	probe.free()
	assert_true(Save.save_game())
	assert_false(_file_text(2).contains("\"probe\""))
	var probe2 := Probe.new()
	add_child_autofree(probe2)
	Save.register("probe", probe2)
	assert_true(Save.load_game())
	assert_eq(probe2.got, {})


func test_continue_applies_the_slot_once_the_game_scene_is_ready() -> void:
	Money.set_balance(5)
	assert_true(Save.start_last_slot())
	assert_eq(Money.balance, 5, "not applied before the scene change")
	await _enter_game()
	assert_eq(Money.balance, 250)


func test_unreadable_slot_file_is_rejected() -> void:
	var file := FileAccess.open(Save.slot_path(1), FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	assert_false(Save.start_slot(1))
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	DirAccess.remove_absolute(Save.slot_path(1))


func test_delete_slot_clears_continue() -> void:
	assert_true(Save.delete_slot(2))
	assert_false(Save.slot_exists(2))
	assert_eq(Save.last_slot(), 0)
	assert_false(Save.delete_slot(2))


func test_save_moves_an_old_save_to_the_backup() -> void:
	_write_save(Save.slot_path(BACKUP_SLOT), 10, 120)
	assert_true(_save_backup_slot(20))
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 20)
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 10)


func test_a_save_under_a_minute_old_keeps_the_older_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 10)
	assert_true(_save_backup_slot(30))
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 30)
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 10, "newer save may not be on disk yet")


func test_a_new_save_replaces_a_broken_backup() -> void:
	_write_broken(Save.backup_path(BACKUP_SLOT))
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 10)
	assert_true(_save_backup_slot(30))
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 30)
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 20, "broken backup counts as none")


func test_a_new_save_becomes_the_backup_when_there_is_none() -> void:
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 0)
	assert_true(_save_backup_slot(30))
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 30)
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 20)


func test_a_broken_save_never_replaces_the_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_broken(Save.slot_path(BACKUP_SLOT))
	assert_true(_save_backup_slot(30))
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 30, "written over the broken one")
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 10)


func test_a_broken_save_loads_its_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_broken(Save.slot_path(BACKUP_SLOT))
	Save._slot = BACKUP_SLOT
	Money.set_balance(0)
	assert_true(Save.load_game())
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	assert_push_error("using its backup")
	assert_eq(Money.balance, 10)


func test_a_slot_with_only_a_backup_shows_loads_and_saves() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	assert_true(Save.slot_exists(BACKUP_SLOT))
	Save._write_last_slot(BACKUP_SLOT)
	assert_eq(Save.last_slot(), BACKUP_SLOT, "Continue finds it")
	var saved_at := int(Time.get_unix_time_from_system()) - 600
	assert_almost_eq(Save.slot_saved_at(BACKUP_SLOT), saved_at, 5, "list shows the backup's date")
	assert_push_error("using its backup")
	Save._slot = BACKUP_SLOT
	Money.set_balance(0)
	assert_true(Save.load_game())
	assert_push_error("using its backup")
	assert_eq(Money.balance, 10)
	assert_true(_save_backup_slot(30))
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 30)
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 10, "backup kept")


func test_delete_removes_the_save_and_its_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 0)
	assert_true(Save.delete_slot(BACKUP_SLOT))
	assert_false(FileAccess.file_exists(Save.slot_path(BACKUP_SLOT)))
	assert_false(FileAccess.file_exists(Save.backup_path(BACKUP_SLOT)))
	assert_false(Save.slot_exists(BACKUP_SLOT))


func test_a_locked_backup_stops_delete_and_keeps_the_save() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 0)
	var lock := FileAccess.open(Save.backup_path(BACKUP_SLOT), FileAccess.READ)
	assert_false(Save.delete_slot(BACKUP_SLOT))
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 20, "newest save kept, so no older one takes over")
	lock.close()


func test_a_failed_write_leaves_the_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	DirAccess.make_dir_recursive_absolute(Save.slot_path(BACKUP_SLOT))
	assert_false(_save_backup_slot(30))
	assert_push_error("cannot open")
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 10)


func test_a_save_that_cannot_become_the_backup_fails_untouched() -> void:
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 600)
	DirAccess.make_dir_recursive_absolute(Save.backup_path(BACKUP_SLOT))
	var started := Time.get_ticks_msec()
	assert_false(_save_backup_slot(30))
	assert_gte(Time.get_ticks_msec() - started, Save.RENAME_RETRY_MSEC, "retried first")
	assert_push_error("cannot move")
	assert_push_warning("took")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 20, "save untouched")


func test_new_game_clears_the_old_save_and_backup() -> void:
	_write_save(Save.backup_path(BACKUP_SLOT), 10, 600)
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 600)
	assert_true(Save.start_new_game(BACKUP_SLOT))
	Save.play_opening = false
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), Money.START_BALANCE, "fresh game")
	assert_false(FileAccess.file_exists(Save.backup_path(BACKUP_SLOT)), "old game cannot come back")
	await _enter_game()


func test_a_slow_save_logs_a_warning() -> void:
	var probe := SlowProbe.new()
	add_child_autofree(probe)
	Save.register("slow", probe)
	assert_true(_save_backup_slot(0))
	assert_push_warning("took")


func test_every_save_reports_and_a_failure_stays_flagged_until_a_save_works() -> void:
	DirAccess.make_dir_recursive_absolute(Save.slot_path(BACKUP_SLOT))
	assert_false(_save_backup_slot(0))
	assert_push_error("cannot open")
	assert_true(Save.last_save_failed)
	_clear_backup_slot()
	assert_true(_save_backup_slot(0))
	assert_false(Save.last_save_failed, "a save that works clears it")
	assert_eq(_reports, [false, true] as Array[bool])


func test_starting_a_slot_clears_an_old_failure() -> void:
	assert_true(_save_backup_slot(0))
	Save._failed = true
	assert_true(Save.start_slot(BACKUP_SLOT))
	assert_false(Save.last_save_failed, "last game's failure is not this one's")
	await _enter_game()


func test_a_background_save_reports_later_on_the_main_thread() -> void:
	assert_true(_save_backup_slot_in_background(40))
	assert_true(_reports.is_empty(), "result comes after the call")
	await _wait_for_report()
	assert_eq(_reports, [true] as Array[bool])
	assert_eq(_report_threads, [OS.get_main_thread_id()] as Array[int], "on the main thread")
	assert_eq(Save._task, -1, "task waited on")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 40)


func test_a_background_save_reports_while_paused() -> void:
	get_tree().paused = true
	assert_true(_save_backup_slot_in_background(45))
	var give_up := Time.get_ticks_msec() + 2000
	while _reports.is_empty() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	get_tree().paused = false
	assert_eq(_reports, [true] as Array[bool], "menus show the result while open")


func test_a_background_save_holds_the_moment_it_was_called() -> void:
	assert_true(_save_backup_slot_in_background(50))
	Money.set_balance(60)
	await _wait_for_report()
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 50)


func test_a_save_waits_for_a_running_background_write() -> void:
	assert_true(_save_backup_slot_in_background(70))
	assert_true(_save_backup_slot(80))
	assert_eq(_reports, [true, true] as Array[bool], "write reported first, then the save")
	assert_eq(_balance_in(Save.backup_path(BACKUP_SLOT)), 70, "write landed whole first")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 80)
	await wait_process_frames(2)
	assert_eq(_reports.size(), 2, "worker's late wake-up reports nothing twice")


func test_a_background_write_never_stands_behind_shaders_being_built() -> void:
	var slow: Array[int] = []
	for i in 4:
		slow.append(WorkerThreadPool.add_task(func() -> void: OS.delay_msec(600)))
	assert_true(_save_backup_slot_in_background(75))
	var since := Time.get_ticks_msec()
	assert_true(_save_backup_slot(85))
	assert_lt(Time.get_ticks_msec() - since, 500, "a quit now would freeze as long")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 85)
	for task in slow:
		WorkerThreadPool.wait_for_task_completion(task)


func test_delete_and_load_wait_for_a_running_background_write() -> void:
	assert_true(_save_backup_slot_in_background(90))
	Money.set_balance(0)
	assert_true(Save.load_game())
	assert_eq(Money.balance, 90, "loads the finished write")
	assert_true(_save_backup_slot_in_background(95))
	assert_true(Save.delete_slot(BACKUP_SLOT))
	assert_false(Save.slot_exists(BACKUP_SLOT), "nothing written after the delete")


func test_new_game_and_continue_wait_for_a_running_background_write() -> void:
	_write_save(Save.slot_path(BACKUP_SLOT), 20, 600)
	assert_true(_save_backup_slot_in_background(100))
	assert_true(Save.start_new_game(BACKUP_SLOT))
	Save.play_opening = false
	assert_eq(Save._task, -1, "write finished before the slot was cleared")
	assert_false(FileAccess.file_exists(Save.backup_path(BACKUP_SLOT)), "old game cannot come back")
	await _enter_game()
	_clear_backup_slot()
	assert_true(_save_backup_slot_in_background(110))
	assert_true(Save.start_slot(BACKUP_SLOT), "slot found once the write lands")
	await _enter_game()
	assert_eq(Money.balance, 110)


func test_a_failed_background_write_reports_and_stays_flagged() -> void:
	DirAccess.make_dir_recursive_absolute(Save.slot_path(BACKUP_SLOT))
	assert_true(_save_backup_slot_in_background(0), "fails only once writing")
	await _wait_for_report()
	assert_push_error("cannot open")
	assert_eq(_reports, [false] as Array[bool])
	assert_true(Save.last_save_failed)


func test_a_background_save_without_a_slot_reports_at_once() -> void:
	Save._slot = 0
	assert_false(Save.save_in_background())
	assert_push_error("no active slot")
	assert_eq(_reports, [false] as Array[bool], "nothing to write, so no wait")
	assert_eq(Save._task, -1)


func test_a_slow_gather_warns_in_background_too() -> void:
	var probe := SlowProbe.new()
	add_child_autofree(probe)
	Save.register("slow", probe)
	assert_true(_save_backup_slot_in_background(0))
	assert_push_warning("took")
	await _wait_for_report()


func test_closing_waits_for_a_running_write_without_reporting() -> void:
	assert_true(_save_backup_slot_in_background(120))
	Save._exit_tree()
	assert_eq(Save._task, -1, "task waited on")
	assert_eq(_balance_in(Save.slot_path(BACKUP_SLOT)), 120, "written whole before the game closes")
	await wait_process_frames(2)
	assert_eq(_reports, [] as Array[bool], "nothing left to show it")


func test_a_failed_load_returns_to_the_menu_and_can_start_again() -> void:
	await _start_and_fail(Save.OPEN_FAILED_TEXT, func() -> void: ResourceLoader.load_threaded_get(Save.GAME_SCENE))
	await _start_after_failure()


func test_loading_ahead_is_used_once_and_let_go() -> void:
	assert_true(_save_backup_slot(40))
	assert_eq(Save.load_ahead(), OK)
	assert_eq(Save.load_ahead(), OK, "asking twice is fine")
	assert_true(Save.start_slot(BACKUP_SLOT))
	await _enter_game()
	assert_eq(Money.balance, 40)
	assert_eq(ResourceLoader.load_threaded_get_status(Save.GAME_SCENE), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no request left holding the island")


func _start_and_fail(text: String, stall: Callable) -> void:
	assert_true(_save_backup_slot(40))
	var before := _file_text(BACKUP_SLOT)
	Money.set_balance(5)
	var told: Array[String] = []
	var listen := func(message: String) -> void: told.append(message)
	Save.open_failed.connect(listen)
	assert_true(Save.start_slot(BACKUP_SLOT))
	await get_tree().process_frame
	assert_true(Save.is_loading())
	stall.call()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not Save.is_loading(), 20), "loading screen gone")
	Save.open_failed.disconnect(listen)
	assert_eq(told, [text] as Array[String])
	assert_push_error("cannot open")
	assert_eq(_file_text(BACKUP_SLOT), before, "save untouched")


func _start_after_failure() -> void:
	assert_true(Save.start_slot(BACKUP_SLOT))
	await _enter_game()
	assert_eq(Money.balance, 40)


func test_a_damaged_slot_says_so() -> void:
	_write_broken(Save.slot_path(BACKUP_SLOT))
	watch_signals(Save)
	assert_false(Save.start_slot(BACKUP_SLOT))
	assert_engine_error("error != Error::OK")
	assert_push_error("is not a valid save file")
	assert_signal_emitted_with_parameters(Save, "open_failed", [Save.BROKEN_SAVE_TEXT])
