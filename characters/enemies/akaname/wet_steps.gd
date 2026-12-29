extends Node

const Spot := preload("res://systems/audio/spot_sound.gd")
const GAITS: Array[StringName] = [&"run", &"crawl", &"prowl_l", &"prowl_r", &"walk"]
const LANDS := 0.25

@export var step_sounds: Array[AudioStream] = []
@export var step_reach: float = 22.0
@export var step_loudness: float = -8.0
@export var idle_sounds: Array[AudioStream] = []
@export var idle_loudness: float = -8.0
@export var idle_wait: Vector2 = Vector2(2.0, 4.5)

var _last := -1
var _wait := 1.0
@onready var _enemy: Enemy = get_parent()

func _physics_process(delta: float) -> void:
	var mover := _enemy.anim_player
	if not _enemy.is_alive() or mover == null or not mover.is_playing():
		return
	var clip := StringName(mover.current_animation)
	if clip in GAITS:
		_walk(mover)
	else:
		_last = -1
	if clip == &"idle" or String(clip).begins_with("prowl"):
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(idle_wait.x, idle_wait.y)
			_play(idle_sounds, idle_loudness)

func _walk(mover: AnimationPlayer) -> void:
	var foot := floori(mover.current_animation_position / mover.current_animation_length * 2.0 + LANDS) % 2
	if foot != _last and _last >= 0 and _enemy.is_on_floor():
		_play(step_sounds, step_loudness)
	_last = foot

func _play(sounds: Array[AudioStream], loudness: float) -> void:
	if not sounds.is_empty():
		Spot.play_at(_enemy.get_parent(), sounds.pick_random(), _enemy.global_position, step_reach, loudness)
