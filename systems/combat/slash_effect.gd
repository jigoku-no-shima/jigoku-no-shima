class_name SlashEffect
extends Node3D

@export var swing_sound: AudioStream
@export var hit_sound: AudioStream

@export_group("Hit Marker")
@export var hit_marker_sound: AudioStream = preload("res://assets/sfx/player/hit_confirm.wav")
@export var hit_marker_volume_db: float = 0.0
@export var hit_marker_pitch_jitter: float = 0.05
@export var kill_marker_pitch: float = 0.85

@onready var audio: AudioStreamPlayer3D = $AudioStreamPlayer3D
@onready var trail: SlashTrail = $Trail
@onready var left_trail: SlashTrail = $LeftTrail

var _marker_audio: AudioStreamPlayer
var _hit_audio: AudioStreamPlayer3D
var weapon_swing_sound: AudioStream
var weapon_hit_sound: AudioStream

func _ready() -> void:
	_marker_audio = AudioStreamPlayer.new()
	_marker_audio.bus = &"SFX"
	_marker_audio.max_polyphony = 4
	add_child(_marker_audio)
	_hit_audio = audio.duplicate()
	add_child(_hit_audio)

func end_trails() -> void:
	trail.end()
	left_trail.end()

func play() -> void:
	_play_sound(audio, weapon_swing_sound if weapon_swing_sound != null else swing_sound)

func play_hit(killed: bool) -> void:
	if killed:
		audio.stop()
	else:
		_play_sound(_hit_audio, weapon_hit_sound if weapon_hit_sound != null else hit_sound)
	_play_hit_marker(killed)

func _play_hit_marker(killed: bool) -> void:
	if hit_marker_sound == null:
		return
	if _marker_audio.stream != hit_marker_sound:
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
