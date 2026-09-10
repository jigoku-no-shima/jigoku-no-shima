class_name NPC
extends CharacterBody3D

@export var display_name: String = "Villager"
@export_multiline var prompt: String = "Wassup homie?"
@export var options: Array[String] = ["No", "Yes"]

@export var face_player: bool = true

@onready var dialogue_camera: Camera3D = $DialogueCamera

var _player: Player
var _talking: bool = false


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func start_dialogue(player: Player) -> void:
	if _talking or Dialogue.active:
		return

	_talking = true
	_player = player

	if face_player:
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.0001:
			look_at(global_position - to_player, Vector3.UP)

	player.enter_dialogue()
	dialogue_camera.current = true

	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(prompt, options)


func _on_choice_made(index: int) -> void:
	_end_dialogue()
	_handle_choice(index)


func _end_dialogue() -> void:
	_talking = false
	if is_instance_valid(_player):
		_player.exit_dialogue()
	_player = null


# will add real logic here
func _handle_choice(index: int) -> void:
	print("%s: player chose '%s'" % [display_name, options[index]])
