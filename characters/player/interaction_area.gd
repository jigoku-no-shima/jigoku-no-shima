extends Area3D

@export var prompt_text: String = "Press {key} to talk"
@export var name_prompt: String = "Press {key} to talk to %s"
@export var pickup_prompt: String = "Press {key} to pick up %s"
@export var give_prompt: String = "Press {key} to give %s"
@export var drop_prompt: String = "Press {key} to drop %s"

@onready var player: Player = get_parent()

var _nearby: Array[Node3D] = []
var _using_pad: bool = false
var _shown: Node3D

const TalkScene := preload("res://systems/talk/talk_scene.gd")
const TalkView := preload("res://systems/talk/talk_view.gd")
const NAMES: Array[StringName] = [&"display_name", &"speaker_name", &"speaker"]
const BOSS_BEAT := 1.7
const BEAT := 0.4
const AWAY := 2.2
const BODY_SHARE := 0.4
const KEEPS := 0.85


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Dialogue.choice_made.connect(_on_dialogue_closed)
	player.held_item_changed.connect(_on_held_item_changed)
	Settings.bindings_changed.connect(_update_prompt)
	Missions.changed.connect(_on_missions_changed)

func _on_dialogue_closed(_index: int) -> void:
	await get_tree().process_frame
	# A choice can open a pausing screen, like the shop
	while is_inside_tree() and get_tree().paused:
		await get_tree().process_frame
	if is_inside_tree():
		_update_prompt()

func _on_missions_changed() -> void:
	if not player.is_talking:
		_update_prompt()

func _on_held_item_changed(item: CarryItem) -> void:
	if item != null:
		_nearby.erase(item)
	_update_prompt()

func _on_body_entered(body: Node3D) -> void:
	if body == player:
		return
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
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_update_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if Dialogue.active or player.is_talking or Missions.is_box_next() or not player.is_alive():
		return

	if event.is_action_pressed("interact"):
		var target := _closest_interactable()
		if target == null:
			return
		get_viewport().set_input_as_handled()
		if target is CarryItem:
			hide_prompt_now()
			player.fetch(target)
		elif target.has_method(&"start_dialogue"):
			hide_prompt_now()
			if target is NPC:
				player.offer(_wanted_by(target))
			target.start_dialogue(player)
			if not target is NPC and player.is_talking and Dialogue.active and Dialogue.holds_foes():
				_stage(target)
			if not (target is NPC or player.is_talking):
				_update_prompt()

	elif event.is_action_pressed("drop"):
		if not player.is_holding():
			var shrine := _closest_interactable()
			if _can_travel_from(shrine):
				get_viewport().set_input_as_handled()
				hide_prompt_now()
				shrine.start_travel(player)
			return
		get_viewport().set_input_as_handled()
		# Dropping it near an NPC that wants it hands it over
		var receiver := _closest_receiver()
		if receiver != null:
			hide_prompt_now()
			player.hand_to(receiver)
		else:
			player.put_down_held_item()

## The item a mission has the hero hand over in this talk, none if there is none
func _wanted_by(npc: NPC) -> StringName:
	if npc.npc_id == &"" or Missions.waits_for(npc.npc_id) != &"":
		return &""
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step != null and step.kind == MissionStep.Kind.TALK and step.target == npc.npc_id and step.item != &"" and Inventory.count(step.item) > 0:
			return step.item
	return &""

func hide_prompt_now() -> void:
	Dialogue.hide_prompt()

func _update_prompt() -> void:
	_prune()
	if Dialogue.active:
		Dialogue.hide_prompt()
		return

	var talk_key := {"key": ControlsMenu.button_name(&"interact", _using_pad)}
	var drop_key := {"key": ControlsMenu.button_name(&"drop", _using_pad)}
	var lines: PackedStringArray = []
	var target := _closest_interactable()
	_shown = target
	if target is CarryItem:
		lines.append(pickup_prompt.format(talk_key) % target.display_name)
	elif target != null:
		var custom: String = target.get(&"interact_prompt") if &"interact_prompt" in target else ""
		var who := _name_of(target)
		if custom != "":
			lines.append(custom.format(talk_key))
		elif who != "":
			lines.append(name_prompt.format(talk_key) % who)
		else:
			lines.append(prompt_text.format(talk_key))

	if player.is_holding():
		var item_name := player.held_item.display_name
		if _closest_receiver() != null:
			lines.append(give_prompt.format(drop_key) % item_name)
		else:
			lines.append(drop_prompt.format(drop_key) % item_name)
	elif _can_travel_from(target):
		lines.append(target.travel_prompt.format(drop_key))

	if lines.is_empty():
		Dialogue.hide_prompt()
	else:
		Dialogue.show_prompt("\n".join(lines))

func _process(_delta: float) -> void:
	if _nearby.size() > 1 and Dialogue.prompt_panel.visible and _closest_interactable() != _shown:
		_update_prompt()

func _name_of(target: Node3D) -> String:
	for key in NAMES:
		if key in target:
			return target.get(key)
	return ""

func _stage(target: Node3D) -> void:
	var front := -target.global_basis.z if target is Enemy else target.global_basis.z
	TalkScene.begin(target, player, null, false, true, TalkView.things_near(target), front, target is Boss).follow_box()
	Dialogue.wait_for_view(BOSS_BEAT if target is Boss else BEAT)

## How far away a thing is, counted further the more the hero looks past it
func _pull_of(node: Node3D) -> float:
	var flat := Vector3(1.0, 0.0, 1.0)
	var way := ((node.global_position - player.global_position) * flat).normalized()
	var looks := (-player.spring_arm_pivot.global_basis.z * flat).normalized() - (player.armature.global_basis.z * flat).normalized() * BODY_SHARE
	var pull := player.global_position.distance_to(node.global_position) * (AWAY - looks.normalized().dot(way))
	return pull * KEEPS if node == _shown else pull

func _can_travel_from(target: Node3D) -> bool:
	return target != null and target.has_method(&"can_travel") and target.can_travel(player)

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
		var distance := _pull_of(node)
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
		var distance := _pull_of(npc)
		if distance < best_distance:
			best_distance = distance
			best = npc
	return best
