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

# load_state receives {} on New Game. A missing key must mean the default.
func register(id: String, system: Object) -> void:
	if _systems.has(id) and is_instance_valid(_systems[id]):
		push_error("Save.register: duplicate id '%s'" % id)
		return
	if not system.has_method("save_state") or not system.has_method("load_state"):
		push_error("Save.register: '%s' must implement save_state() and load_state(data)" % id)
		return
	_systems[id] = system

func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))

func has_any_slot() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		if slot_exists(slot):
			return true
	return false

# Unix time (UTC) of the slot's last save. 0 when its empty
func slot_saved_at(slot: int) -> int:
	return int(_read_slot(slot).get("saved_at", 0))

# Slot opened most recently by start_new_game or start_slot, 0 when none
func last_slot() -> int:
	if not FileAccess.file_exists(LAST_SLOT_PATH):
		return 0
	var slot := FileAccess.get_file_as_string(LAST_SLOT_PATH).strip_edges().to_int()
	if slot < 1 or slot > SLOT_COUNT or not slot_exists(slot):
		return 0
	return slot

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

func start_last_slot() -> bool:
	var slot := last_slot()
	if slot == 0:
		return false
	return start_slot(slot)

func save_game() -> bool:
	if _slot == 0:
		push_error("Save.save_game: no active slot")
		return false
	var systems := {}
	for id in _live_systems():
		systems[id] = _systems[id].save_state()
	var err := DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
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

# Applies the active slot to the systems registered right now
func load_game() -> bool:
	if _slot == 0:
		push_error("Save.load_game: no active slot")
		return false
	var data := _read_slot(_slot)
	if data.is_empty():
		return false
	_apply_systems(data["systems"])
	return true

func delete_slot(slot: int) -> bool:
	if not _valid_slot(slot) or not slot_exists(slot):
		return false
	return DirAccess.remove_absolute(slot_path(slot)) == OK

func _valid_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		push_error("Save: slot %d is outside 1..%d" % [slot, SLOT_COUNT])
		return false
	return true

# {} when the slot is empty or unreadable
func _read_slot(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("systems") is Dictionary):
		push_error("Save: %s is not a valid save file" % path)
		return {}
	return data

func _write_last_slot(slot: int) -> void:
	var file := FileAccess.open(LAST_SLOT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Save: cannot open %s (%s)" % [LAST_SLOT_PATH, error_string(FileAccess.get_open_error())])
		return
	file.store_string(str(slot))
	file.close()

# Drops entries whose node was freed with its scene
func _live_systems() -> Array:
	for id in _systems.keys():
		if not is_instance_valid(_systems[id]):
			_systems.erase(id)
	return _systems.keys()

# Every live system gets its slice, or {} so it falls back to defaults
func _apply_systems(systems: Dictionary) -> void:
	for id in _live_systems():
		_systems[id].load_state(systems.get(id, {}))

# Deferred: removing the current scene fails while it is still being added, e.g. from _ready
func _enter_game(apply_pending: bool) -> void:
	var tree := get_tree()
	if apply_pending:
		tree.scene_changed.connect(_on_game_scene_ready, CONNECT_ONE_SHOT)
	var err := tree.change_scene_to_file(GAME_SCENE)
	if err != OK:
		if apply_pending:
			tree.scene_changed.disconnect(_on_game_scene_ready)
		_pending = {}
		push_error("Save: cannot open %s (%s)" % [GAME_SCENE, error_string(err)])

# scene_changed fires once every node in the new scene has run _ready
func _on_game_scene_ready() -> void:
	_apply_systems(_pending)
	_pending = {}
