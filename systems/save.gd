extends Node

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

var _systems: Dictionary = {}

# Callers implement save_state() -> Dictionary and load_state(data: Dictionary)
func register(id: String, system: Object) -> void:
	if _systems.has(id):
		push_error("Save.register: duplicate id '%s'" % id)
		return
	if not system.has_method("save_state") or not system.has_method("load_state"):
		push_error("Save.register: '%s' must implement save_state() and load_state(data)" % id)
		return
	_systems[id] = system

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
	var systems := {}
	for id in _systems:
		systems[id] = _systems[id].save_state()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Save.save_game: cannot open %s (%s)" % [SAVE_PATH, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify({"version": SAVE_VERSION, "systems": systems}, "\t"))
	file.close()
	return true

func load_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (data is Dictionary) or not (data.get("systems") is Dictionary):
		push_error("Save.load_game: %s is not a valid save file" % SAVE_PATH)
		return false
	var systems: Dictionary = data["systems"]
	for id in _systems:
		if systems.has(id):
			_systems[id].load_state(systems[id])
	return true

func delete_save() -> bool:
	if not has_save():
		return false
	return DirAccess.remove_absolute(SAVE_PATH) == OK
