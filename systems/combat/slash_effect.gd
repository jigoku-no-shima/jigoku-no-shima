class_name SlashEffect
extends Node3D

@export var swing_sound: AudioStream
@export var hit_sound: AudioStream
@export var duration: float = 0.2
@export var start_angle: float = 90.0
@export var end_angle: float = 0.0

@export_group("Punch")
@export var punch_hit_sound: AudioStream

@export_group("Hit Marker")
@export var hit_marker_sound: AudioStream = preload("res://assets/sfx/hit-marker.mp3")
@export var hit_marker_volume_db: float = 0.0
@export var hit_marker_pitch_jitter: float = 0.05
@export var kill_marker_pitch: float = 0.85

@onready var sprite: Sprite3D = $Sprite3D
@onready var audio: AudioStreamPlayer3D = $AudioStreamPlayer3D

var _tween: Tween
var _marker_audio: AudioStreamPlayer
var _hit_audio: AudioStreamPlayer3D
var roll: float = 0.0
var weapon_swing_sound: AudioStream
var weapon_hit_sound: AudioStream

func _ready() -> void:
	sprite.visible = false
	_marker_audio = AudioStreamPlayer.new()
	_marker_audio.bus = &"SFX"
	_marker_audio.max_polyphony = 4
	add_child(_marker_audio)
	_hit_audio = audio.duplicate()
	add_child(_hit_audio)

func play() -> void:
	if _tween != null:
		_tween.kill()
	_set_sweep(start_angle)
	sprite.modulate.a = 1.0
	sprite.visible = true

	_tween = create_tween().set_parallel()
	_tween.tween_method(_set_sweep, start_angle, end_angle, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(sprite, "modulate:a", 0.0, duration) \
		.set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(sprite.hide)

	_play_sound(audio, weapon_swing_sound if weapon_swing_sound != null else swing_sound)

func play_hit(killed: bool) -> void:
	if killed:
		audio.stop()
	else:
		_play_sound(_hit_audio, weapon_hit_sound if weapon_hit_sound != null else hit_sound)
	_play_hit_marker(killed)

func play_punch_hit(killed: bool) -> void:
	_play_sound(_hit_audio, punch_hit_sound)
	_play_hit_marker(killed)
	
func _play_hit_marker(killed: bool) -> void:
	if hit_marker_sound == null:
		return
	_marker_audio.stream = hit_marker_sound
	_marker_audio.volume_db = hit_marker_volume_db
	if killed:
		_marker_audio.pitch_scale = kill_marker_pitch
	else:
		_marker_audio.pitch_scale = 1.0 + randf_range(-hit_marker_pitch_jitter, hit_marker_pitch_jitter)
	_marker_audio.play()

func _play_sound(player: AudioStreamPlayer3D, sound: AudioStream) -> void:
	if sound == null:
		return
	player.stream = sound
	player.play()

func _set_sweep(angle: float) -> void:
		basis = Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(angle))
