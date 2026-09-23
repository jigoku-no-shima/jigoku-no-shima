class_name NPC
extends CharacterBody3D

signal item_received(item_id: StringName, choice_index: int)

enum TalkMode { NORMAL, ITEM }

@export var display_name: String = "Villager"
@export_multiline var prompt: String = "May I follow you on your journey?"
@export var options: Array[String] = ["No", "Yes"]
@export var face_player: bool = true

@export var move_speed: float = 2.0
@export var idle_duration: float = 2.0
@export var interact_duration: float = 0.2
# for future reference, change this if you don't want the npc to track in the inspector
@export var track_range: float = 6.0 
# same thing for the stopping distance
@export var stop_distance: float = 1.5
@export var follow_distance: float = 2.5
@export var waypoints: Array[Node3D] = []
@export var waypoint_reach_distance: float = 0.5
@export_group("Item Delivery")
@export var accepted_item_id: StringName = &"temp_cube"
@export_multiline var item_prompt: String = "Oh! You brought this for me? Thank you!"
@export var item_options: Array[String] = ["You're welcome", "Take care of it"]
@export var accept_item_once: bool = true
@onready var dialogue_camera: Camera3D = $DialogueCamera
@onready var state_machine: StateMachine = $StateMachine

const lerp_value := 0.15

var _player: Player
var _talking: bool = false
var following: bool = false
var has_received_item: bool = false
var _mode: TalkMode = TalkMode.NORMAL
var _received_item_id: StringName = &""

func _ready() -> void:
	if accepted_item_id != &"" and not Items.exists(accepted_item_id):
		push_error("NPC: unknown accepted_item_id %s on %s" % [accepted_item_id, name])

func get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player

func distance_to_player() -> float:
	var player := get_player()
	if player == null:
		return INF
	return global_position.distance_to(player.global_position)

func horizontal_distance_to(point: Vector3) -> float:
	var flat := point - global_position
	flat.y = 0.0
	return flat.length()
	
func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

func move_toward_point(point: Vector3, speed: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	direction = direction.normalized()
	velocity.x = lerp(velocity.x, direction.x * speed, lerp_value)
	velocity.z = lerp(velocity.z, direction.z * speed, lerp_value)
	face_toward(point)

func stop_moving() -> void:
	velocity.x = lerp(velocity.x, 0.0, lerp_value)
	velocity.z = lerp(velocity.z, 0.0, lerp_value)

func face_toward(point: Vector3) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), lerp_value)

func look_at_player() -> void:
	var player := get_player()
	if face_player and player != null:
		face_toward(player.global_position)

func start_dialogue(player: Player) -> void:
	if _talking or Dialogue.active:
		return
	
	_mode = TalkMode.NORMAL 
	_talking = true
	_player = player
	state_machine.change_state(&"Interact")

func accepts_item(item: CarryItem) -> bool:
	if item == null or accepted_item_id == &"":
		return false
	if accept_item_once and has_received_item:
		return false
	return item.item_id == accepted_item_id

func can_receive_item(item: CarryItem) -> bool:
	return accepts_item(item) and not _talking and not Dialogue.active
	
func receive_item(player: Player, item: CarryItem) -> bool:
	if not can_receive_item(item):
		return false
	has_received_item = true
	_received_item_id = item.item_id
	item.consume(self)
	_mode = TalkMode.ITEM
	_talking = true
	_player = player
	state_machine.change_state(&"Interact")
	return true
	
func begin_talking() -> void:
	if is_instance_valid(_player):
		_player.enter_dialogue()
	dialogue_camera.current = true
	
	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	if _mode == TalkMode.ITEM:
		Dialogue.show_dialogue(item_prompt, item_options)
	else:
		Dialogue.show_dialogue(prompt, options)
	state_machine.change_state(&"Talking")

func _on_choice_made(index: int) -> void:
	var mode := _mode
	_mode = TalkMode.NORMAL
	_end_dialogue()
	if mode == TalkMode.ITEM:
		_handle_item_choice(index) 
	else:
		_handle_choice(index)        

func _end_dialogue() -> void:
	_talking = false
	if is_instance_valid(_player):
		_player.exit_dialogue()
	_player = null
	state_machine.change_state(&"Idle")

func _handle_choice(index: int) -> void:
	# print("%s: player chose '%s'" % [display_name, options[index]])
	match options[index]:
		"Yes":
			following = true
			state_machine.change_state(&"Chase")
		"No":
			following = false
			
func _handle_item_choice(index: int) -> void:
	item_received.emit(_received_item_id, index)
	_received_item_id = &""
