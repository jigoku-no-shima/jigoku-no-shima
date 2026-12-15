extends Node

signal changed
## The player picked another mission for the corner tracker
signal tracked_changed

const _MISSIONS: Array = [
	preload("res://systems/missions/lost_himeko.tres"),
	preload("res://systems/missions/where_am_i.tres"),
	preload("res://systems/missions/lost_kairi.tres"),
	preload("res://systems/missions/sticky_situation.tres"),
	preload("res://systems/missions/field_work.tres"),
	preload("res://systems/missions/seek_the_elder.tres"),
	preload("res://systems/missions/broken_twig.tres"),
	preload("res://systems/missions/splinter.tres"),
	preload("res://systems/missions/smithing_cube.tres"),
	preload("res://systems/missions/find_joen.tres"),
	preload("res://systems/missions/the_seal.tres"),
	preload("res://systems/missions/warden.tres"),
	preload("res://systems/missions/the_summit.tres"),
	preload("res://systems/missions/jigoku_no_shima.tres"),
	preload("res://systems/missions/the_truth.tres")
]

const FIRST_MISSION := &"where_am_i"
## Plays with every "Obtained" popup
const OBTAINED_SOUND := preload("res://assets/sfx/ui/chime3.wav")
## Follows the coins on a reward line, so the payout stands out
const COIN_ICON := preload("res://shop/coin.svg")

var _by_id: Dictionary = {}
var _active: Array[StringName] = []
var _done: Array[StringName] = []
var _popups: Array[Dictionary] = []
var _step: Dictionary = {}
# Missions sent back to an earlier talk by a failed escort, so that talk says its retry_line
var _retrying: Array[StringName] = []
# Mission the player picked to show in the corner tracker. Empty shows the oldest active one
var _tracked: StringName = &""
var _popup_audio: AudioStreamPlayer

func _ready() -> void:
	for mission: MissionData in _MISSIONS:
		_by_id[mission.id] = mission
	Inventory.changed.connect(_check_items)
	Save.register("missions", self)
	_popup_audio = AudioStreamPlayer.new()
	_popup_audio.bus = &"SFX"
	# Popups pause the game as they open, and their sound should still finish
	_popup_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_popup_audio)

func get_mission(id: StringName) -> MissionData:
	return _by_id.get(id)

func active() -> Array[StringName]:
	return _active.duplicate()

func done() -> Array[StringName]:
	return _done.duplicate()

## Show this active mission in the corner tracker, ahead of the others
func track(id: StringName) -> void:
	if not id in _active or id == _tracked:
		return
	_tracked = id
	tracked_changed.emit()

## Mission the corner tracker shows: the one the player picked while it's active, else the oldest
func tracked() -> StringName:
	if _tracked in _active:
		return _tracked
	return _active[0] if not _active.is_empty() else &""

## True while popups (Mission Complete, New Mission) are still waiting to show
func has_popups() -> bool:
	return not _popups.is_empty()

func is_done(id: StringName) -> bool:
	return id in _done

func step_number(id: StringName) -> int:
	if is_done(id):
		return get_mission(id).steps.size()
	return _step.get(id, 0)

func current_step(id: StringName) -> MissionStep:
	if not id in _active:
		return null
	return get_mission(id).steps[_step[id]]
	
func start(id: StringName) -> void:
	if id in _active or id in _done:
		return
	var mission := get_mission(id)
	if mission == null or mission.steps.is_empty():
		push_error("Missions.start: unknown id or no steps: %s" % id)
		return
	_active.append(id)
	_step[id] = 0
	var intro := mission.start_text if mission.start_text != "" else mission.description
	_popups.append({"speaker": "New Mission", "heading": mission.title, "text": intro, "note": "Press M to see your missions"})
	if mission.start_notice != "":
		_popups.append({"speaker": "", "text": mission.start_notice, "centered": true, "sound": OBTAINED_SOUND})
	for item_id in mission.start_items:
		var item := Items.get_item(item_id)
		if item == null:
			push_error("Missions.start: %s gives unknown item %s" % [id, item_id])
		elif Inventory.add(item_id, 1):
			_popups.append(_obtained_popup(item))
		else:
			_popups.append({"speaker": "", "text": "Your bag is full, so you couldn't take the %s." % item.display_name, "centered": true})
	changed.emit()
	_check_items()
	_skip_beaten(id)

func talked_to(npc_id: StringName) -> void:
	_step_done(MissionStep.Kind.TALK, npc_id)

func reached(area_id: StringName) -> void:
	_step_done(MissionStep.Kind.GO_TO, area_id)

func picked_up(item_id: StringName) -> void:
	_step_done(MissionStep.Kind.PICK_UP, item_id)

## An enemy with this id was beaten
func defeated(enemy_id: StringName) -> void:
	_step_done(MissionStep.Kind.DEFEAT, enemy_id)

func escorting(npc_id: StringName) -> bool:
	for id in active():
		if _is_escort(current_step(id), npc_id):
			return true
	return false

func escort_arrived(npc_id: StringName, area_id: StringName = &"") -> void:
	for id in active():
		var step := current_step(id)
		if _is_escort(step, npc_id) and step.destination == area_id:
			_next_step(id)

func escort_failed(npc_id: StringName, reason: String = "") -> void:
	var failed := false
	for id in active():
		if _is_escort(current_step(id), npc_id):
			_step[id] = _escort_restart(id)
			_mark_retrying(id)
			failed = true
	if not failed:
		return
	if reason != "":
		notify("Mission Failed", reason)
	changed.emit()

func notify(speaker: String, text: String) -> void:
	_popups.append({"speaker": speaker, "text": text})

func _is_escort(step: MissionStep, npc_id: StringName) -> bool:
	return step != null and step.kind == MissionStep.Kind.ESCORT and step.target == npc_id

func _mark_retrying(id: StringName) -> void:
	if not id in _retrying:
		_retrying.append(id)

func _escort_restart(id: StringName) -> int:
	var steps := get_mission(id).steps
	var at: int = _step[id]
	if at > 0:
		var before: MissionStep = steps[at - 1]
		if before.kind == MissionStep.Kind.TALK and before.target == steps[at].target:
			return at - 1
	return at

## Every page a TALK step makes this NPC say: line, then more_lines. Empty if none
func talk_lines(npc_id: StringName) -> Array[String]:
	var lines: Array[String] = []
	for id in active():
		var step := current_step(id)
		if step != null and step.kind == MissionStep.Kind.TALK and step.target == npc_id and step.line != "":
			if id in _retrying and step.retry_line != "":
				lines.append(step.retry_line)
			else:
				lines.append(step.line)
				lines.append_array(step.more_lines)
			break
	return lines

## Button for the last page of this NPC's TALK step. Empty if none
func talk_reply(npc_id: StringName) -> String:
	for id in active():
		var step := current_step(id)
		if step != null and step.kind == MissionStep.Kind.TALK and step.target == npc_id and step.line != "":
			return step.reply
	return ""

## What every villager says while an active mission sets everyone_line. Empty if none does
func everyone_line() -> String:
	for id in active():
		var line := get_mission(id).everyone_line
		if line != "":
			return line
	return ""

func talk_line(npc_id: StringName) -> String:
	for id in active():
		var step := current_step(id)
		if step != null and step.kind == MissionStep.Kind.TALK and step.target == npc_id and step.line != "":
			return step.retry_line if id in _retrying and step.retry_line != "" else step.line
	return ""
	
func gave(npc_id: StringName, item_id: StringName) -> void:
	for id in active():
		if _wants(id, npc_id, item_id):
			_next_step(id)

func wants_item(npc_id: StringName, item_id: StringName) -> bool:
	return give_step(npc_id, item_id) != null

## The active Give step that wants this item handed to this NPC, or null
func give_step(npc_id: StringName, item_id: StringName) -> MissionStep:
	for id in active():
		if _wants(id, npc_id, item_id):
			return current_step(id)
	return null

func _wants(id: StringName, npc_id: StringName, item_id: StringName) -> bool:
	var step := current_step(id)
	return step != null and step.kind == MissionStep.Kind.GIVE and step.target == npc_id and step.item == item_id
	
func _step_done(kind: MissionStep.Kind, target: StringName) -> void:
	for id in active():
		var step := current_step(id)
		if step != null and step.kind == kind and step.target == target and not _reward_blocked(id):
			_next_step(id)

func _reward_blocked(id: StringName) -> bool:
	var mission := get_mission(id)
	if _step[id] < mission.steps.size() - 1 or mission.reward_item == &"":
		return false
	var reward := Items.get_item(mission.reward_item)
	if reward == null or (reward.unique and Inventory.count(reward.id) > 0) or Inventory.can_add(reward.id, 1):
		return false
	notify("", "Your bag is full. Make room for the %s, then come back." % reward.display_name)
	return true

func _check_items() -> void:
	for id in active():
		var step := current_step(id)
		if step != null and step.kind == MissionStep.Kind.PICK_UP and _has_item(step.target):
			_next_step(id)

func _has_item(item_id: StringName) -> bool:
	if Inventory.count(item_id) > 0:
		return true
	var player := get_tree().get_first_node_in_group("player") as Player
	return player != null and player.is_holding() and player.held_item.item_id == item_id

func _next_step(id: StringName) -> void:
	_hand_over_item(current_step(id))
	_retrying.erase(id)
	_step[id] += 1
	if _step[id] >= get_mission(id).steps.size():
		_finish(id)
	else:
		changed.emit()
		_check_items()
		_skip_beaten(id)

func _skip_beaten(id: StringName) -> void:
	var step := current_step(id)
	if step != null and step.kind == MissionStep.Kind.DEFEAT and get_tree().get_first_node_in_group(&"player") != null and not _enemy_standing(step.target):
		_next_step(id)

func _enemy_standing(enemy_id: StringName) -> bool:
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if node.get(&"enemy_id") == enemy_id and not node.is_queued_for_deletion() and node.has_method(&"is_alive") and node.is_alive():
			return true
	return false

## A talk that hands over a mission item (the doll to Kairi, the sap to Cedar) takes it from the bag
func _hand_over_item(step: MissionStep) -> void:
	if step != null and step.kind == MissionStep.Kind.TALK and step.item != &"" and Inventory.count(step.item) > 0:
		Inventory.remove(step.item, 1)

func _finish(id: StringName) -> void:
	var mission := get_mission(id)
	_active.erase(id)
	_step.erase(id)
	_done.append(id)
	var text := mission.complete_text
	var received := PackedStringArray()
	# An item reward gets its own "Obtained" popup right after Mission Complete
	var obtained: Array[Dictionary] = []
	var reward := Items.get_item(mission.reward_item) if mission.reward_item != &"" else null
	# A one-of-a-kind reward already in the bag isn't given again
	if reward != null and not (reward.unique and Inventory.count(reward.id) > 0):
		if Inventory.add(mission.reward_item, 1):
			obtained.append(_obtained_popup(reward))
		else:
			text += "\n\nYour bag is full, so you couldn't take the %s." % reward.display_name
	if mission.reward_money > 0:
		Money.add(mission.reward_money)
		received.append("%d coins" % mission.reward_money)
	var note := "Received  \u2014  %s" % "   \u00b7   ".join(received) if not received.is_empty() else ""
	# The coin icon sits right after the coin amount
	var coin: Texture2D = COIN_ICON if mission.reward_money > 0 else null
	_popups.append({"speaker": "Mission Complete", "heading": mission.title, "text": text, "note": note, "note_icon": coin, "sound": mission.complete_sound})
	_popups.append_array(obtained)
	if mission.complete_notice != "":
		_popups.append({"speaker": "", "text": mission.complete_notice, "centered": true})
	changed.emit()
	if mission.next_mission != &"":
		start(mission.next_mission)

## "Obtained 1 <item>" with the chime, as every item given by a mission shows it
func _obtained_popup(item: ItemData) -> Dictionary:
	return {"speaker": "", "text": "Obtained 1 %s" % item.display_name, "centered": true, "sound": OBTAINED_SOUND}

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
	Dialogue.show_dialogue(popup["text"], options, popup["speaker"], popup.get("centered", false), popup.get("heading", ""), popup.get("note", ""), popup.get("note_icon"))
	var sound: AudioStream = popup.get("sound")
	if sound != null:
		_popup_audio.stream = sound
		_popup_audio.play()

func _on_popup_closed(_index: int, player: Player) -> void:
	player.exit_dialogue()

func save_state() -> Dictionary:
	var active_ids := []
	var steps := {}
	for id in _active:
		active_ids.append(String(id))
		steps[String(id)] = _step[id]
	var done_ids := []
	for id in _done:
		done_ids.append(String(id))
	var retrying := []
	for id in _retrying:
		retrying.append(String(id))
	return {"active": active_ids, "done": done_ids, "steps": steps, "retrying": retrying, "tracked": String(_tracked)}

func load_state(data: Dictionary) -> void:
	_active.clear()
	_done.clear()
	_step.clear()
	_popups.clear()
	_retrying.clear()
	_tracked = StringName(data.get("tracked", ""))
	if data.is_empty():
		start(FIRST_MISSION)
		return
	var steps: Dictionary = data.get("steps", {})
	for id in data.get("active", []):
		var mission := get_mission(StringName(id))
		if mission != null:
			_active.append(StringName(id))
			_step[StringName(id)] = clampi(int(steps.get(id, 0)), 0, mission.steps.size() - 1)
			if current_step(StringName(id)).kind == MissionStep.Kind.ESCORT:
				_step[StringName(id)] = _escort_restart(StringName(id))
				_mark_retrying(StringName(id))
	for id in data.get("retrying", []):
		if StringName(id) in _active:
			_mark_retrying(StringName(id))
	for id in data.get("done", []):
		if _by_id.has(StringName(id)):
			_done.append(StringName(id))
	for id in done():
		if get_mission(id).next_mission != &"":
			start(get_mission(id).next_mission)
	changed.emit()
	_check_items()
	# The level removes beaten bosses in its own load_state, which runs after this one
	_skip_all_beaten.call_deferred()

## After loading, a Defeat step whose enemy is already gone counts as done (a save from
## before that mission followed the one the player was on, with its boss already beaten)
func _skip_all_beaten() -> void:
	for id in active():
		_skip_beaten(id)
