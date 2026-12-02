## Plays the music of the BiomeZone child the player is standing in.
## When the zone changes, the old track fades out, then the new one fades in.
## Earlier children win where zones overlap. Outside every zone, music fades to silence.
extends Node

const SILENT_DB := -40.0

@export var fade_out_time: float = 1.5
@export var fade_in_time: float = 1.5
## Seconds between checks of which zone the player is in
@export var check_interval: float = 0.25

var _audio: AudioStreamPlayer
var _zone: BiomeZone
var _tween: Tween
var _wait: float = 0.0

func _ready() -> void:
	# Keep music going while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"Music"
	_audio.finished.connect(_on_finished)
	add_child(_audio)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = check_interval
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var zone := _zone_at(player.global_position)
	if zone != _zone:
		_switch_to(zone)

func _zone_at(point: Vector3) -> BiomeZone:
	for child in get_children():
		var zone := child as BiomeZone
		if zone != null and zone.music != null and zone.contains(point):
			return zone
	return null

func _switch_to(zone: BiomeZone) -> void:
	var same_track := zone != null and _zone != null and zone.music == _zone.music
	_zone = zone
	if same_track:
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if _audio.playing:
		_tween.tween_property(_audio, "volume_db", SILENT_DB, fade_out_time)
		_tween.tween_callback(_audio.stop)
	if zone != null:
		_tween.tween_callback(_start.bind(zone.music))
		_tween.tween_property(_audio, "volume_db", zone.volume_db, fade_in_time)

func _start(music: AudioStream) -> void:
	# Every biome track loops, even if its import doesn't
	if "loop" in music:
		music.set("loop", true)
	_audio.stream = music
	_audio.volume_db = SILENT_DB
	_audio.play()

## Backup for streams without a loop setting
func _on_finished() -> void:
	if _zone != null and _audio.stream == _zone.music:
		_audio.play()
