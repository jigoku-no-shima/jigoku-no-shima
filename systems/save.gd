extends Node

const SAVE_DIR := "user://saves"
const LAST_SLOT_PATH := "user://saves/last_slot"
const SAVE_VERSION := 1
const SLOT_COUNT := 3
const GAME_SCENE := "res://game.tscn"

var _systems: Dictionary = {}
var _slot: int = 0
var _pending: Dictionary = {}

var active_slot: int:
	get:
		return _slot

## Register a system by id. Needs save_state() and load_state(data)
## load_state receives {} on New Game. A missing key must mean the default.
func register(id: String, system: Object) -> void:
	if _systems.has(id) and is_instance_valid(_systems[id]):
		push_error("Save.register: duplicate id '%s'" % id)
		return
	if not system.has_method("save_state") or not system.has_method("load_state"):
		push_error("Save.register: '%s' must implement save_state() and load_state(data)" % id)
		return
	_systems[id] = system

## Builds slot path
func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

## Check if slot file exists
func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))

## Check if any slot file exists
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
	if not _valid_slot(slot):
		return false
	_slot = slot
	_apply_systems({})
	if not save_game():
		_slot = 0
		return false
	_write_last_slot(slot)
	_enter_game.call_deferred(false)
	return true

## Read slot and start game
func start_slot(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	var data := _read_slot(slot)
	if data.is_empty():
		return false
	_slot = slot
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

## Ask every system for what to save then save it.
func save_game() -> bool:
	if _slot == 0: # No slot is open?
		push_error("Save.save_game: no active slot")
		return false
	var systems := {}
	for id in _live_systems(): # Get all registered systems
		systems[id] = _systems[id].save_state()
	var err := DirAccess.make_dir_recursive_absolute(SAVE_DIR) # Folder structure creation
	if err != OK: # If failed to create folders.
		push_error("Save.save_game: cannot create %s (%s)" % [SAVE_DIR, error_string(err)])
		return false
	var path := slot_path(_slot)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Save.save_game: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"systems": systems,
	}, "\t"))
	file.close()
	return true

## Applies the active slot to the systems registered right now (used when already in the game)
func load_game() -> bool:
	if _slot == 0:
		push_error("Save.load_game: no active slot")
		return false
	var data := _read_slot(_slot)
	if data.is_empty():
		return false
	_apply_systems(data["systems"])
	return true

## Delete slot file. False if slot is empty
func delete_slot(slot: int) -> bool:
	if not _valid_slot(slot) or not slot_exists(slot):
		return false
	return DirAccess.remove_absolute(slot_path(slot)) == OK

## Check if slot is 1 to 3. Errors if not
func _valid_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		push_error("Save: slot %d is outside 1..%d" % [slot, SLOT_COUNT])
		return false
	return true

## {} when the slot is empty or unreadable
func _read_slot(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("systems") is Dictionary):
		push_error("Save: %s is not a valid save file" % path)
		return {}
	return data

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

## Swap to game scene then apply pending data if any
func _enter_game(apply_pending: bool) -> void:
	var tree := get_tree()
	if apply_pending: # If data is waiting to be applied
		tree.scene_changed.connect(_on_game_scene_ready, CONNECT_ONE_SHOT)
	var err := tree.change_scene_to_file(GAME_SCENE) # Try to swap scenes.
	if err != OK:
		if apply_pending:
			tree.scene_changed.disconnect(_on_game_scene_ready)
		_pending = {}
		push_error("Save: cannot open %s (%s)" % [GAME_SCENE, error_string(err)])

## Hands the loaded slot to every system once the game scene is ready
func _on_game_scene_ready() -> void:
	_apply_systems(_pending)
	_pending = {}
