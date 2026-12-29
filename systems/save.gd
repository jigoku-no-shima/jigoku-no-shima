extends Node

const SAVE_DIR := "user://saves"
const LAST_SLOT_PATH := "user://saves/last_slot"
const SAVE_VERSION := 1
const SLOT_COUNT := 3
const GAME_SCENE := "res://game.tscn"
const BACKUP_MIN_AGE_SEC := 60 # Trust saves this old to be on disk
const RENAME_RETRY_MSEC := 100 # Retry this long, since antivirus briefly locks fresh files
const SLOW_SAVE_USEC := 16667 # Warn past one frame at 60 fps
const NO_TERRAIN_TEXT := "The island could not load.\nKeep every file from the download together in the same folder, then open the game again."
const OPEN_FAILED_TEXT := "The game could not open.\nTry downloading the game again."
const CANNOT_SAVE_TEXT := "The game could not save in this slot.\nCheck that your disk has free space, then try again."
const BROKEN_SAVE_TEXT := "This save is damaged and cannot be opened."
const STUCK_SEC := 300.0
const LOADING_SCREEN := preload("res://ui/loading/loading_screen.gd")
## Frames the loading screen stays up after the game appears, while its first frames compile shaders
const LOADING_HOLD_FRAMES := 3
const FILMS: Array[String] = ["res://cine/opening/film.tscn", "res://cine/opening/dawn.tscn"]
const LOADED := 0.6
const SETTLED := 0.65
const BUILT := 0.85
const BUILD_DEPTH := 3
const COVER_FRAMES := 10

## Fires after each save, true if it worked. Background saves fire once written
signal saved(ok: bool)

## Fires when the game cannot open, with a message for the player
signal open_failed(message: String)

var _systems: Dictionary = {}
var _slot: int = 0
var _pending: Dictionary = {}
var _failed: bool = false
var _task: int = -1 # Background write under way. -1 if none
var _task_ok: bool = false # Set by worker, read once its task is done
var play_opening := false
var _loading: CanvasLayer = null # Loading screen while the game scene loads in the background
var _reached := 0.0
var _still := 0.0
var _looked := 0
var _steps := 0
var _steps_done := 0
var _apply_pending := false # Hand _pending to the systems once the loading game scene is in

var active_slot: int:
	get:
		return _slot

## True after failed save, until one works or slot starts
var last_save_failed: bool:
	get:
		return _failed

## Register a system by id. Needs save_state() and load_state(data)
## On New Game only autoloads get load_state({}). A missing key must mean the default.
func register(id: String, system: Object) -> void:
	if _systems.has(id) and is_instance_valid(_systems[id]):
		push_error("Save.register: duplicate id '%s'" % id)
		return
	if not system.has_method("save_state") or not system.has_method("load_state"):
		push_error("Save.register: '%s' must implement save_state() and load_state(data)" % id)
		return
	_systems[id] = system

## True while the game scene loads in the background, behind the loading screen
func is_loading() -> bool:
	return _loading != null

func _ready() -> void:
	set_process(false) # Only polls while the game scene is loading

## Builds slot path
func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

## Builds backup path
func backup_path(slot: int) -> String:
	return "%s/slot_%d.bak" % [SAVE_DIR, slot]

## Check if slot has save or backup
func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(backup_path(slot))

## Check if any slot has save or backup
func has_any_slot() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		if slot_exists(slot):
			return true
	return false

## Reads unix timestamp of slot. 0 if empty
func slot_saved_at(slot: int) -> int:
	return int(_read_slot(slot).get("saved_at", 0))

## Which slot was opened most recently. 0 if none
func last_slot() -> int:
	if not FileAccess.file_exists(LAST_SLOT_PATH):
		return 0
	var slot := FileAccess.get_file_as_string(LAST_SLOT_PATH).strip_edges().to_int()
	if slot < 1 or slot > SLOT_COUNT or not slot_exists(slot):
		return 0
	return slot

## Reset slot to defaults then enter game fresh
func start_new_game(slot: int) -> bool:
	if not _valid_slot(slot) or is_loading() or not _can_open_game():
		return false
	_wait_for_write()
	# Clear old game first, so it never becomes backup
	if slot_exists(slot) and not delete_slot(slot):
		push_error("Save.start_new_game: cannot clear slot %d" % slot)
		open_failed.emit(CANNOT_SAVE_TEXT)
		return false
	_slot = slot
	_apply_systems({})
	if not save_game():
		_slot = 0
		open_failed.emit(CANNOT_SAVE_TEXT)
		return false
	_write_last_slot(slot)
	play_opening = true
	_enter_game.call_deferred(false)
	return true

## Read slot and start game
func start_slot(slot: int) -> bool:
	if not _valid_slot(slot) or is_loading() or not _can_open_game():
		return false
	_wait_for_write()
	var data := _read_slot(slot)
	if data.is_empty():
		open_failed.emit(BROKEN_SAVE_TEXT)
		return false
	_slot = slot
	play_opening = false
	# Flag outlives game scene, so last game's failure never shows in this one
	_failed = false
	_write_last_slot(slot)
	_pending = data["systems"]
	_enter_game.call_deferred(true)
	return true

## Start the slot played last. False if none
func start_last_slot() -> bool:
	var slot := last_slot()
	if slot == 0:
		return false
	return start_slot(slot)

## Wait for background write, then gather and write slot. False if it failed
func save_game() -> bool:
	_wait_for_write()
	var started := Time.get_ticks_usec()
	var text := _save_text()
	var ok := not text.is_empty() and _keep_backup(_slot) and _write_slot(_slot, text)
	_warn_if_slow("save_game", started)
	_report(ok)
	return ok

## Gather now, write on worker, report through saved. False if failed early
func save_in_background() -> bool:
	_wait_for_write()
	var started := Time.get_ticks_usec()
	var text := _save_text()
	if text.is_empty():
		_report(false)
		return false
	# Only slot number and finished text cross threads, so nothing is shared
	_task = WorkerThreadPool.add_task(_write_on_worker.bind(_slot, text), true)
	_warn_if_slow("save_in_background", started)
	return true

## Gather every system into save text. Empty if it failed
func _save_text() -> String:
	if _slot == 0: # No slot is open?
		push_error("Save.save_game: no active slot")
		return ""
	var systems := {}
	for id in _live_systems():
		systems[id] = _systems[id].save_state()
	var err := DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
		push_error("Save.save_game: cannot create %s (%s)" % [SAVE_DIR, error_string(err)])
		return ""
	return JSON.stringify({
		"version": SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"systems": systems,
	}, "\t")

## Warn if save took main thread over one frame
func _warn_if_slow(caller: String, started: int) -> void:
	var took := Time.get_ticks_usec() - started
	if took > SLOW_SAVE_USEC: # Slower than one frame?
		push_warning("Save.%s: took %.1f ms" % [caller, took / 1000.0])

## Run on worker thread, so touch only arguments and _task_ok
func _write_on_worker(slot: int, text: String) -> void:
	_task_ok = _keep_backup(slot) and _write_slot(slot, text)
	_on_write_done.call_deferred(WorkerThreadPool.get_caller_task_id())

## Report worker's result on main thread. Nothing if already reported
func _on_write_done(task: int) -> void:
	if task == _task:
		_wait_for_write()

## Wait for background write then report it. Nothing if none
func _wait_for_write() -> void:
	if _task == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_report(_task_ok)

## Keep result then tell listeners
func _report(ok: bool) -> void:
	_failed = not ok
	saved.emit(ok)

## Finish background write as game closes, or file is cut off mid-write
func _exit_tree() -> void:
	# Nothing left to show result, so wait without reporting
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

## Applies the active slot to the systems registered right now (used when already in the game)
func load_game() -> bool:
	if _slot == 0:
		push_error("Save.load_game: no active slot")
		return false
	_wait_for_write()
	var data := _read_slot(_slot)
	if data.is_empty():
		return false
	_apply_systems(data["systems"])
	return true

## Delete slot save and backup. False if slot is empty or any file stays
func delete_slot(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	_wait_for_write()
	if not slot_exists(slot):
		return false
	# Remove backup first, so failure never leaves only older save
	for path in [backup_path(slot), slot_path(slot)]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	return true

## Check the island can load before touching any slot. Tells the menu why if not
func _can_open_game() -> bool:
	# Terrain3D ships as a DLL beside the exe, never inside it. Without it the island cannot load
	if not ClassDB.class_exists(&"Terrain3D"):
		push_error("Save: Terrain3D is missing, so %s cannot load" % GAME_SCENE)
		open_failed.emit(NO_TERRAIN_TEXT)
		return false
	return true

## Check if slot is 1 to 3. Errors if not
func _valid_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		push_error("Save: slot %d is outside 1..%d" % [slot, SLOT_COUNT])
		return false
	return true

## Reads slot save, or its backup if save is missing or broken. {} if neither reads
func _read_slot(slot: int) -> Dictionary:
	var data := _read_file(slot_path(slot))
	if data.is_empty():
		data = _read_file(backup_path(slot))
		if not data.is_empty():
			push_error("Save: slot %d save is missing or broken, using its backup" % slot)
	return data

## Reads one save file. {} if missing or not a save
func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("systems") is Dictionary):
		push_error("Save: %s is not a valid save file" % path)
		return {}
	return data

## Move valid save to backup, unless too new and good backup exists. False if stuck
func _keep_backup(slot: int) -> bool:
	var path := slot_path(slot)
	var backup := backup_path(slot)
	var current := _read_file(path)
	if current.is_empty(): # Missing or broken? Keep old backup
		return true
	var age := int(Time.get_unix_time_from_system()) - int(current.get("saved_at", 0))
	if age >= 0 and age < BACKUP_MIN_AGE_SEC and not _read_file(backup).is_empty(): # Too new to replace good backup?
		return true
	var give_up := Time.get_ticks_msec() + RENAME_RETRY_MSEC
	while DirAccess.rename_absolute(path, backup) != OK:
		if Time.get_ticks_msec() >= give_up:
			push_error("Save.save_game: cannot move %s to %s" % [path, backup])
			return false
		OS.delay_msec(1)
	return true

## Write slot file then read it back. False if it did not land whole
func _write_slot(slot: int, text: String) -> bool:
	var path := slot_path(slot)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Save.save_game: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path) != text: # Close reports no write errors, so read it back
		push_error("Save.save_game: %s was not written whole" % path)
		return false
	return true

## Write slot number to last_slot file
func _write_last_slot(slot: int) -> void:
	var file := FileAccess.open(LAST_SLOT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Save: cannot open %s (%s)" % [LAST_SLOT_PATH, error_string(FileAccess.get_open_error())])
		return
	file.store_string(str(slot))
	file.close()

## Drops entries whose node was freed or does not exist anymore
func _live_systems() -> Array:
	for id in _systems.keys():
		if not is_instance_valid(_systems[id]):
			_systems.erase(id)
	return _systems.keys()

## Give every live system its saved data. {} if none so it uses defaults
func _apply_systems(systems: Dictionary) -> void:
	for id in _live_systems():
		_systems[id].load_state(systems.get(id, {}))

func load_ahead() -> Error:
	var status := ResourceLoader.load_threaded_get_status(GAME_SCENE)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED:
		return OK
	if status == ResourceLoader.THREAD_LOAD_FAILED:
		ResourceLoader.load_threaded_get(GAME_SCENE)
	return ResourceLoader.load_threaded_request(GAME_SCENE)

## Load the game scene on a background thread behind a loading screen, so the window keeps
## drawing (on the web a one-go load froze the page for over a minute). _process swaps it in
func _enter_game(apply_pending: bool) -> void:
	var err := load_ahead()
	if err != OK:
		_open_failed(err)
		return
	_apply_pending = apply_pending
	_reached = 0.0
	_still = 0.0
	_looked = Time.get_ticks_usec()
	_loading = LOADING_SCREEN.new()
	get_tree().root.add_child(_loading)
	for early in _early():
		ResourceLoader.load_threaded_request(early)
	set_process(true)

## Move the loading line along, and swap to the game scene once it has loaded
func _process(_delta: float) -> void:
	var progress := []
	var now := Time.get_ticks_usec()
	match ResourceLoader.load_threaded_get_status(GAME_SCENE, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.set_progress(progress[0] * LOADED, LOADED)
			_still = 0.0 if progress[0] > _reached else _still + minf((now - _looked) / 1e6, 0.25)
			_looked = now
			_reached = maxf(_reached, progress[0])
			if _still > STUCK_SEC:
				set_process(false)
				_restart_game()
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_swap_to_game(ResourceLoader.load_threaded_get(GAME_SCENE))
		_:
			set_process(false)
			ResourceLoader.load_threaded_get(GAME_SCENE)
			_open_failed(ERR_CANT_OPEN)

## Swap to the loaded game scene, apply pending data if any, then let the loading screen go
func _swap_to_game(scene: PackedScene) -> void:
	var tree := get_tree()
	var kept: Array[Resource] = []
	_loading.set_progress(LOADED, SETTLED)
	for early in _early():
		while ResourceLoader.load_threaded_get_status(early) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		kept.append(ResourceLoader.load_threaded_get(early))
	var queued := WorkerThreadPool.add_task(func() -> void: pass)
	while not WorkerThreadPool.is_task_completed(queued):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(queued)
	for i in COVER_FRAMES:
		if _loading.covered:
			break
		await tree.process_frame
	_loading.cover()
	_loading.set_progress(SETTLED, BUILT)
	var game := scene.instantiate()
	_steps = 0
	_steps_done = 0
	_watch_build(game, BUILD_DEPTH)
	if _apply_pending: # If data is waiting to be applied
		tree.scene_changed.connect(_on_game_scene_ready, CONNECT_ONE_SHOT)
	var err := tree.change_scene_to_node(game)
	if err != OK:
		if _apply_pending:
			tree.scene_changed.disconnect(_on_game_scene_ready)
		game.free()
		_open_failed(err)
		return
	RenderingServer.viewport_set_disable_3d(tree.root.get_viewport_rid(), true)
	keep_drawing()
	await tree.scene_changed
	_refresh_particles(game)
	RenderingServer.viewport_set_disable_3d(tree.root.get_viewport_rid(), tree.root.disable_3d)
	_loading.set_progress(BUILT, 1.0)
	tree.root.move_child(_loading, -1)
	for i in LOADING_HOLD_FRAMES:
		await tree.physics_frame
	_loading.set_progress(1.0)
	for i in LOADING_HOLD_FRAMES:
		await tree.process_frame
	_loading.close()
	_loading = null

func _early() -> Array[String]:
	var paths: Array[String] = []
	if play_opening:
		paths.append_array(FILMS)
	return paths

func keep_drawing() -> void:
	if _loading != null:
		_loading.draw_now()

func keep_drawing_through(node: Node) -> void:
	if _loading == null:
		return
	for part in [node] + node.find_children("*", "", true, false):
		part.tree_entered.connect(keep_drawing, CONNECT_ONE_SHOT)
		part.ready.connect(keep_drawing, CONNECT_ONE_SHOT)

func _watch_build(node: Node, depth: int) -> void:
	_steps += 2
	node.tree_entered.connect(_on_built, CONNECT_ONE_SHOT)
	node.ready.connect(_on_built, CONNECT_ONE_SHOT)
	if depth > 0:
		for child in node.get_children():
			_watch_build(child, depth - 1)

func _refresh_particles(game: Node) -> void:
	for particles: GPUParticles3D in game.find_children("*", "GPUParticles3D", true, false):
		RenderingServer.particles_set_amount(particles.get_base(), particles.amount + 1)
		RenderingServer.particles_set_amount(particles.get_base(), particles.amount)

func _on_built() -> void:
	_steps_done += 1
	if _loading != null:
		_loading.set_progress(lerpf(SETTLED, BUILT, float(_steps_done) / _steps), BUILT)
		keep_drawing()
		keep_drawing.call_deferred()

## The game scene would not load. Drop the loading screen and tell the menu
func _open_failed(err: Error) -> void:
	_pending = {}
	if _loading != null:
		_loading.queue_free()
		_loading = null
	push_error("Save: cannot open %s (%s)" % [GAME_SCENE, error_string(err)])
	open_failed.emit(OPEN_FAILED_TEXT)

## A stuck load never ends, not even on a second try, so open the game again
func _restart_game() -> void:
	push_error("Save: %s is stuck loading, the game restarts" % GAME_SCENE)
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()

## Hands the loaded slot to every system once the game scene is ready
func _on_game_scene_ready() -> void:
	_apply_systems(_pending)
	_pending = {}
