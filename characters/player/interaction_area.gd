extends Area3D

@export var prompt_text: String = "Press {key} to talk"
@export var pickup_prompt: String = "Press {key} to pick up %s"
@export var give_prompt: String = "Press {key} to give %s"
@export var drop_prompt: String = "Press {key} to drop %s"

const PAD_BUTTON_NAMES := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
}

@onready var player: Player = get_parent()

var _nearby: Array[Node3D] = []
var _using_pad: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Dialogue.choice_made.connect(_on_dialogue_closed)
	player.held_item_changed.connect(_on_held_item_changed)

func _on_dialogue_closed(_index: int) -> void:
	await get_tree().process_frame
	# A choice can open a pausing screen, like the shop
	while is_inside_tree() and get_tree().paused:
		await get_tree().process_frame
	if is_inside_tree():
		_update_prompt()

func _on_held_item_changed(item: CarryItem) -> void:
	if item != null:
		_nearby.erase(item)
	_update_prompt()

func _on_body_entered(body: Node3D) -> void:
	if body == player:
		return
	# NPCs, carry items, and anything else that can talk, such as a boss you can speak to
	if not (body is NPC or body is CarryItem or body.has_method(&"start_dialogue")):
		return
	if body in _nearby:
		return
	_nearby.append(body)
	_update_prompt()

func _on_body_exited(body: Node3D) -> void:
	if body in _nearby:
		_nearby.erase(body)
		_update_prompt()

func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
	if not pad and not (event is InputEventKey or event is InputEventMouseButton):
		return
	if pad != _using_pad:
		_using_pad = pad
		_update_prompt()

func _unhandled_input(event: InputEvent) -> void:
	# Mission popups open one after another. A press between two must not talk to whoever is near
	if Dialogue.active or player.is_talking or Missions.has_popups():
		return

	if event.is_action_pressed("interact"):
		var target := _closest_interactable()
		if target == null:
			return
		get_viewport().set_input_as_handled()
		if target is CarryItem:
			player.pick_up(target)
		elif target.has_method(&"start_dialogue"):
			hide_prompt_now()
			target.start_dialogue(player)

	elif event.is_action_pressed("drop"):
		if not player.is_holding():
			return
		get_viewport().set_input_as_handled()
		# Dropping it near an NPC that wants it hands it over
		var receiver := _closest_receiver()
		if receiver != null:
			hide_prompt_now()
			player.give_held_item_to(receiver)
		else:
			player.drop_held_item()

func hide_prompt_now() -> void:
	Dialogue.hide_prompt()

func _update_prompt() -> void:
	_prune()
	if Dialogue.active:
		Dialogue.hide_prompt()
		return

	var talk_key := {"key": _key_label(&"interact")}
	var drop_key := {"key": _key_label(&"drop")}
	var lines: PackedStringArray = []
	var target := _closest_interactable()
	if target is CarryItem:
		lines.append(pickup_prompt.format(talk_key) % target.display_name)
	elif target != null:
		# Things like shrines can ask for their own wording, such as "Press T to pray"
		var custom: String = target.get(&"interact_prompt") if &"interact_prompt" in target else ""
		lines.append((custom if custom != "" else prompt_text).format(talk_key))

	if player.is_holding():
		var item_name := player.held_item.display_name
		if _closest_receiver() != null:
			lines.append(give_prompt.format(drop_key) % item_name)
		else:
			lines.append(drop_prompt.format(drop_key) % item_name)

	if lines.is_empty():
		Dialogue.hide_prompt()
	else:
		Dialogue.show_prompt("\n".join(lines))

func _key_label(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if _using_pad and event is InputEventJoypadButton:
			return PAD_BUTTON_NAMES.get(event.button_index, str(event.button_index))
		if not _using_pad and event is InputEventKey:
			var key: InputEventKey = event
			if key.physical_keycode == KEY_NONE:
				return OS.get_keycode_string(key.keycode)
			if DisplayServer.get_name() == "headless":
				return OS.get_keycode_string(key.physical_keycode)
			return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode))
	return String(action)

func _prune() -> void:
	for i in range(_nearby.size() - 1, -1, -1):
		var node := _nearby[i]
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			_nearby.remove_at(i)
		elif node is CarryItem and node.is_held:
			_nearby.remove_at(i)

func _closest_interactable() -> Node3D:
	_prune()
	var holding := player.is_holding()
	var best: Node3D = null
	var best_distance := INF
	for node in _nearby:
		if node is CarryItem and holding:
			continue
		if node.has_method(&"is_interactable") and not node.is_interactable():
			continue
		var distance: float = player.global_position.distance_squared_to(node.global_position)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best

func _closest_receiver() -> NPC:
	_prune()
	if not player.is_holding():
		return null
	var best: NPC = null
	var best_distance := INF
	for node in _nearby:
		var npc := node as NPC
		if npc == null or not npc.accepts_item(player.held_item):
			continue
		var distance: float = player.global_position.distance_squared_to(npc.global_position)
		if distance < best_distance:
			best_distance = distance
			best = npc
	return best
