## A cave Onibi that never fights. Given a line, the player can walk up and talk to it
extends StaticBody3D

const INTERACT_LAYER := 8 # Layer 4, which the player's interaction area looks for

@export var speaker: String = "Onibi"
## What it says. Empty means it cannot be talked to
@export_multiline var line: String = ""
## The player's button under the line
@export var reply: String = "Goodbye"

var _player: Player

func _ready() -> void:
	if line != "":
		collision_layer |= INTERACT_LAYER

func is_interactable() -> bool:
	return line != "" and _player == null

## Called by the player's interaction area
func start_dialogue(player: Player) -> void:
	if not is_interactable() or Dialogue.active:
		return
	_player = player
	player.enter_dialogue()
	var options: Array[String] = [reply]
	Dialogue.choice_made.connect(_on_choice, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(line, options, speaker)

func _on_choice(_index: int) -> void:
	var player := _player
	_player = null
	if is_instance_valid(player):
		player.exit_dialogue()
