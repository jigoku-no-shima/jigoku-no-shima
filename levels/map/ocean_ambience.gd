## Loops an ocean sound while the player is near the shore.
## Checks the terrain around the player for ground below sea level (or no terrain, which is open sea).
## The closer the water, the louder it gets. Plays on the Ambience bus, so it mixes with the biome music.
extends Node

const SILENT_DB := -40.0
const DIRECTIONS := 16

@export var terrain: Node3D
## The sea surface. Its height is sea level
@export var sea: Node3D
@export var sound: AudioStream
@export var volume_db: float = 0.0
## Farthest distance from water that the ocean can be heard
@export var hear_distance: float = 30.0
## Spacing between the rings checked around the player
@export var step: float = 3.0
## Seconds between shore checks
@export var check_interval: float = 0.25
## Seconds to blend to a new volume
@export var fade_time: float = 0.75

var _audio: AudioStreamPlayer
var _tween: Tween
var _wait: float = 0.0
var _target_db: float = SILENT_DB

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"Ambience"
	_audio.volume_db = SILENT_DB
	_audio.stream = _looping(sound)
	_audio.finished.connect(_on_finished)
	add_child(_audio)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = check_interval
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or sound == null or terrain == null:
		return
	var distance := _distance_to_water(player.global_position)
	var target := SILENT_DB
	if distance <= hear_distance:
		# Fade by loudness, so it grows evenly as the player walks toward the shore
		var closeness := 1.0 - distance / hear_distance
		target = maxf(volume_db + linear_to_db(closeness), SILENT_DB)
	_fade_to(target)

## Nearest water within hear_distance, or INF if none
func _distance_to_water(from: Vector3) -> float:
	if _is_water(from):
		return 0.0
	var radius := step
	while radius <= hear_distance:
		for i in DIRECTIONS:
			var angle := TAU * i / DIRECTIONS
			var point := from + Vector3(cos(angle), 0.0, sin(angle)) * radius
			if _is_water(point):
				return radius
		radius += step
	return INF

func _is_water(point: Vector3) -> bool:
	var height: float = terrain.get(&"data").get_height(point)
	var sea_level := sea.global_position.y if sea != null else 0.0
	return is_nan(height) or height < sea_level

func _fade_to(target: float) -> void:
	if is_equal_approx(target, _target_db):
		return
	_target_db = target
	if target > SILENT_DB and not _audio.playing:
		_audio.play()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_audio, "volume_db", target, fade_time)
	if target <= SILENT_DB:
		_tween.tween_callback(_audio.stop)

## Make a WAV loop over its whole length, since its import doesn't loop
func _looping(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream

## Backup in case the stream still ends
func _on_finished() -> void:
	if _target_db > SILENT_DB:
		_audio.play()
