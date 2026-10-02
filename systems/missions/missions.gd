extends Node

signal changed

const _MISSIONS: Array = [
	preload("res://systems/missions/where_am_i.tres"),
]

const FIRST_MISSION := &"where_am_i"

var _by_id: Dictionary = {}
var _active: Array[StringName] = []
var _done: Array[StringName] = []
var _popups: Array[Dictionary] = []

func _ready() -> void:
	for mission: MissionData in _MISSIONS:
		_by_id[mission.id] = mission
	Save.register("missions", self)

func get_mission(id: StringName) -> MissionData:
	return _by_id.get(id)

func active() -> Array[StringName]:
	return _active.duplicate()

func done() -> Array[StringName]:
	return _done.duplicate()

func is_done(id: StringName) -> bool:
	return id in _done

func start(id: StringName) -> void:
	if id in _active or id in _done:
		return
	var mission := get_mission(id)
	if mission == null:
		push_error("Missions.start: unknown id %s" % id)
		return
	_active.append(id)
	_popups.append({"speaker": "New Mission", "text": "%s\n\n%s\n\n(Press M to see your missions)" % [mission.title, mission.description]})
	changed.emit()

func talked_to(npc_id: StringName) -> void:
	for id in active():
		if get_mission(id).talk_to == npc_id:
			_finish(id)

func _finish(id: StringName) -> void:
	var mission := get_mission(id)
	_active.erase(id)
	_done.append(id)
	_popups.append({"speaker": "Mission Complete", "text": "%s\n\n%s" % [mission.title, mission.complete_text]})
	changed.emit()
	if mission.next_mission != &"":
		start(mission.next_mission)

func _process(_delta: float) -> void:
	if _popups.is_empty() or Dialogue.active:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.is_talking:
		return
	var popup: Dictionary = _popups.pop_front()
	var options: Array[String] = ["OK"]
	player.enter_dialogue()
	Dialogue.choice_made.connect(_on_popup_closed.bind(player), CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(popup["text"], options, popup["speaker"])

func _on_popup_closed(_index: int, player: Player) -> void:
	player.exit_dialogue()

func save_state() -> Dictionary:
	var active_ids := []
	for id in _active:
		active_ids.append(String(id))
	var done_ids := []
	for id in _done:
		done_ids.append(String(id))
	return {"active": active_ids, "done": done_ids}

func load_state(data: Dictionary) -> void:
	_active.clear()
	_done.clear()
	_popups.clear()
	if data.is_empty():
		start(FIRST_MISSION)
		return
	for id in data.get("active", []):
		if _by_id.has(StringName(id)):
			_active.append(StringName(id))
	for id in data.get("done", []):
		if _by_id.has(StringName(id)):
			_done.append(StringName(id))
	changed.emit()
