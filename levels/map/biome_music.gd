## Plays the music of the BiomeZone child the player is standing in.
## When the track changes, the old one fades out, then the new one fades in.
## Earlier children win where zones overlap. Outside every zone, music fades to silence.
## Something like a shop can take over with play_override(), then give it back with clear_override().
extends Node

const SILENT_DB := -40.0
const GROUP := &"biome_music"

@export var fade_out_time: float = 1.5
@export var fade_in_time: float = 1.5
## Seconds between checks of which zone the player is in
@export var check_interval: float = 0.25

var _audio: AudioStreamPlayer
var _zone: BiomeZone
var _override: AudioStream
var _override_db: float = 0.0
# Track playing or fading in now, so the same one is never restarted
var _current: AudioStream
# Where each track left off, so coming back resumes it instead of starting over
var _resume_at: Dictionary = {}
var _tween: Tween
var _wait: float = 0.0

func _ready() -> void:
	add_to_group(GROUP)
	# Keep music going while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"Music"
	_audio.finished.connect(_on_finished)
	add_child(_audio)

## Play music over the biome's, like a merchant's song while their shop is open
func play_override(music: AudioStream, volume_db: float = 0.0) -> void:
	_override = music
	_override_db = volume_db
	_update()

## Go back to the biome's music
func clear_override() -> void:
	_override = null
	_update()

func is_overridden() -> bool:
	return _override != null

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = check_interval
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	_zone = _zone_at(player.global_position)
	_update()

func _zone_at(point: Vector3) -> BiomeZone:
	for child in get_children():
		var zone := child as BiomeZone
		if zone != null and zone.music != null and zone.contains(point):
			return zone
	return null

func _update() -> void:
	var music: AudioStream = _override
	var volume := _override_db
	if music == null and _zone != null:
		music = _zone.music
		volume = _zone.volume_db
	if music == _current:
		return
	_current = music
	if _tween != null:
		_tween.kill()
	if music == null and not _audio.playing:
		return
	_tween = create_tween()
	# Same track still fading out, like a quick step out of a zone and back: just fade it back up
	if music != null and _audio.playing and _audio.stream == music:
		_tween.tween_property(_audio, "volume_db", volume, fade_in_time)
		return
	if _audio.playing:
		_tween.tween_property(_audio, "volume_db", SILENT_DB, fade_out_time)
		_tween.tween_callback(_stop_and_remember)
	if music != null:
		_tween.tween_callback(_start.bind(music))
		_tween.tween_property(_audio, "volume_db", volume, fade_in_time)

func _stop_and_remember() -> void:
	if _audio.stream != null:
		_resume_at[_audio.stream] = _audio.get_playback_position()
	_audio.stop()

func _start(music: AudioStream) -> void:
	# Every track loops, even if its import doesn't
	if "loop" in music:
		music.set("loop", true)
	_audio.stream = music
	_audio.volume_db = SILENT_DB
	_audio.play(_resume_at.get(music, 0.0))

## Backup for streams without a loop setting
func _on_finished() -> void:
	if _current != null and _audio.stream == _current:
		_audio.play()
