## A Jizo shrine the player can pray at to make it their respawn point and refill their health
extends StaticBody3D

@export var sound: AudioStream = preload("res://assets/sfx/ui/chime2.wav")
## Where the player respawns, relative to the shrine. In front of it by default
@export var respawn_offset: Vector3 = Vector3(0, 0.5, 1.5)
@export var interact_prompt: String = "Press {key} to pray"
## How fast praying fills the player's health back to full
@export var heal_per_second: float = 40.0

var _audio: AudioStreamPlayer3D

func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = sound
	_audio.bus = &"SFX"
	_audio.position.y = 1.0
	add_child(_audio)

func is_interactable() -> bool:
	return true

## Called by the player's interaction area. Sets the respawn point and refills health, no conversation
func start_dialogue(player: Player) -> void:
	player.set_checkpoint(global_transform * respawn_offset)
	player.stats.refill_health(heal_per_second)
	_audio.play()
