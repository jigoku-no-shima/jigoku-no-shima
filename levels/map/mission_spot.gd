extends StaticBody3D

@export var spot_id: StringName = &""
@export var interact_prompt: String = "Press {key} to look"
@export_multiline var text: String = ""
@export var button: String = "Leave"
@export var gives_item: StringName = &""
@export_group("Taken away")
## Left here by the hero instead of taken
@export var leaves_item: StringName = &""
## What he takes out of the world, gone for good once mission is past step
@export var thing: Node3D
@export var mission: StringName = &""
@export var step: int = 0

const HeldThing := preload("res://characters/player/held_thing.gd")
const TAKE_LOCK := 0.56
const LEAVE_LOCK := 0.6

var _player: Player
var _act: HandAct

func _ready() -> void:
	add_to_group(&"mission_spot")
	if thing != null:
		Missions.changed.connect(_show_thing)
		_show_thing.call_deferred()

func is_interactable() -> bool:
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step.kind == MissionStep.Kind.TALK and step.target == spot_id:
			return true
	return false

func start_dialogue(player: Player) -> void:
	_player = player
	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(text, [button])

func _on_choice_made(_index: int) -> void:
	_reach()
	if gives_item != &"":
		Inventory.add(gives_item, 1)
		Missions.obtained(Items.get_item(gives_item))
	Missions.talked_to(spot_id)

func _reach() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var at := thing.global_position if thing != null else global_position
	if gives_item != &"":
		_act = HandAct.quick(_player, &"pick", at, TAKE_LOCK)
		_act.at(&"grab", _grab.bind(at))
	elif leaves_item != &"":
		_act = HandAct.quick(_player, &"place", at, LEAVE_LOCK)
		_act.hold(HeldThing.make(leaves_item), Vector3.INF, true)
		_act.at(&"set", _leave)
	else:
		return
	_act.ended.connect(func(_whole: bool) -> void:
		_act = null
		_show_thing())

func _grab(from: Vector3) -> void:
	_act.hold(HeldThing.make(gives_item), from)
	if thing != null:
		thing.hide()

func _leave() -> void:
	_act.let_go_of_thing().queue_free()

func _show_thing() -> void:
	if thing != null and _act == null:
		thing.visible = not Missions.is_done(mission) and Missions.step_number(mission) <= step
