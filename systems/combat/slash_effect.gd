class_name SlashEffect
extends Node3D

@export var swing_sound: AudioStream
@export var hit_sound: AudioStream
@export var duration: float = 0.2
@export var start_angle: float = 90.0
@export var end_angle: float = 0.0

@onready var sprite: Sprite3D = $Sprite3D
@onready var audio: AudioStreamPlayer3D = $AudioStreamPlayer3D

var _tween: Tween

func _ready() -> void:
	sprite.visible = false

func play() -> void:
	if _tween != null:
		_tween.kill()
	rotation_degrees.x = start_angle
	sprite.modulate.a = 1.0
	sprite.visible = true

	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "rotation_degrees:x", end_angle, duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(sprite, "modulate:a", 0.0, duration) \
			.set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(sprite.hide)

	_play_sound(swing_sound)

func play_hit(killed: bool) -> void:
	if killed:
		audio.stop()             
	else:
		_play_sound(hit_sound)   

func _play_sound(sound: AudioStream) -> void:
	if sound == null:
		return
	audio.stream = sound
	audio.play()
