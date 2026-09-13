class_name NPC
extends CharacterBody3D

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

@onready var dialogue_camera: Camera3D = $DialogueCamera
@onready var state_machine: StateMachine = $StateMachine

const lerp_value := 0.15

var _player: Player
var _talking: bool = false
var following: bool = false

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
	
	_talking = true
	_player = player
	state_machine.change_state(&"Interact")

func begin_talking() -> void:
	if is_instance_valid(_player):
		_player.enter_dialogue()
	dialogue_camera.current = true
	
	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(prompt, options)
	state_machine.change_state(&"Talking")

func _on_choice_made(index: int) -> void:
	_end_dialogue()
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
			
