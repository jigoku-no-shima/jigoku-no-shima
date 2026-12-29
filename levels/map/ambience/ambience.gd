extends Node

const GROUP := &"ambience"
const BUS := &"Ambience"
const VOICES := 5
const LOOK_SECONDS := 0.25
const BETWEEN_CALLS := 1.2
const TRY_AGAIN := 2.0
const SILENT_DB := -60.0
const DUSK := 0.34
const NIGHTFALL := 0.44
const DAWN := 0.80
const MORNING := 0.92
const BLEND := 0.05
const HUSHED := 0.16
const HUSH_FADE := 0.7

@export var day_night: Node
@export var fade_seconds: float = 4.0
@export var sway: float = 0.18
@export_group("Quieter under")
@export var film_db: float = -9.0
@export var boss_db: float = -8.0
@export var talk_db: float = -5.0
@export var duck_speed: float = 14.0
@export_group("Hush")
@export var hush_gap := Vector2(240, 480)
@export var hush_seconds := Vector2(5, 8)
@export var hush_ends: Array[AudioStream] = []
@export var hush_end_db: float = 0.0
@export var ends_after: StringName = &"the_truth"

var zone: AmbienceZone
var _beds: Dictionary[AudioStream, AudioStreamPlayer] = {}
var _powers: Dictionary[AudioStream, float] = {}
var _wanted: Dictionary[AudioStream, float] = {}
var _loudest: Dictionary[AudioStream, float] = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _look := 0.0
var _call_wait := 3.0
var _clock := 0.0
var _duck := SILENT_DB
var _hush_wait := 0.0
var _hush_left := 0.0
var _hush := 1.0

@onready var _lowered: AudioEffectAmplify = AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0)


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hush_wait = randf_range(hush_gap.x, hush_gap.y)
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = BUS
		voice.unit_size = 12.0
		voice.max_distance = 110.0
		add_child(voice)
		_voices.append(voice)
	_lowered.volume_db = _duck


func _exit_tree() -> void:
	_lowered.volume_db = 0.0


func _process(delta: float) -> void:
	_clock += delta
	_duck = move_toward(_duck, _duck_wanted(), duck_speed * delta * (4.0 if _duck < -20.0 else 1.0))
	_lowered.volume_db = _duck
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_SECONDS
		zone = zone_at(player.global_position)
		_wanted.clear()
		if zone != null:
			_wanted.assign(zone.beds(dusk_share(), night_share()))
	_blend(delta)
	if zone == null:
		return
	_run_hush(delta, player.global_position)
	if _hush_left <= 0.0:
		_run_calls(delta, player.global_position)


func zone_at(point: Vector3) -> AmbienceZone:
	for child in get_children():
		if child is AmbienceZone and child.contains(point):
			return child
	return null


func night_share() -> float:
	var now: float = day_night.clock()
	return smoothstep(NIGHTFALL - BLEND, NIGHTFALL + BLEND, now) * (1.0 - smoothstep(DAWN - BLEND, DAWN + BLEND, now))


func dusk_share() -> float:
	return smoothstep(DUSK - BLEND, DUSK + BLEND, day_night.clock()) * (1.0 - smoothstep(NIGHTFALL - BLEND, NIGHTFALL + BLEND, day_night.clock()))


func time_flag() -> int:
	var now: float = day_night.clock()
	if now < DUSK or now >= MORNING:
		return 1
	return 2 if now < NIGHTFALL else 4 if now < DAWN else 8


func play_at(sound: AudioStream, at: Vector3, db: float = 0.0, pitch: float = 1.0) -> bool:
	for voice in _voices:
		if voice.playing:
			continue
		voice.stream = sound
		voice.volume_db = db
		voice.pitch_scale = pitch
		voice.global_position = at
		voice.play()
		return true
	return false


func _blend(delta: float) -> void:
	for bed in _wanted:
		if not _powers.has(bed):
			_powers[bed] = 0.0
			_beds[bed] = _new_bed(bed)
	for bed: AudioStream in _powers.keys():
		var wanted: float = _wanted.get(bed, 0.0)
		_loudest[bed] = maxf(wanted, _loudest.get(bed, 0.0))
		_powers[bed] = move_toward(_powers[bed], wanted, _loudest[bed] * delta / fade_seconds)
		if _powers[bed] <= 0.0 and wanted <= 0.0:
			_beds[bed].queue_free()
			_beds.erase(bed)
			_powers.erase(bed)
			_loudest.erase(bed)
			continue
		_beds[bed].volume_linear = sqrt(_powers[bed]) * _hush * _breath()


func _new_bed(bed: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = bed
	player.bus = BUS
	player.volume_db = SILENT_DB
	add_child(player)
	player.play(randf() * bed.get_length())
	return player


func _breath() -> float:
	return 1.0 + sway * (sin(_clock * 0.21) + sin(_clock * 0.083 + 1.7)) / 2.0


func _run_calls(delta: float, from: Vector3) -> void:
	_call_wait -= delta
	if _voices.all(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing):
		return
	for call: AmbienceCall in zone.calls():
		call.wait -= delta
		if call.wait > 0.0 or _call_wait > 0.0 or not call.times & time_flag():
			continue
		var at: Variant = call.place(from)
		if at == null or not play_at(call.next_sound(), at, call.volume_db, 1.0 + randf_range(-call.pitch_spread, call.pitch_spread)):
			call.wait = TRY_AGAIN
			continue
		call.wait = randf_range(call.gap.x, call.gap.y)
		_call_wait = BETWEEN_CALLS


func _run_hush(delta: float, from: Vector3) -> void:
	_hush = move_toward(_hush, HUSHED if _hush_left > 0.0 else 1.0, delta / HUSH_FADE)
	if _hush_left > 0.0:
		_hush_left -= delta
		if _hush_left <= 0.0 and not hush_ends.is_empty():
			play_at(hush_ends.pick_random(), from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 60.0, hush_end_db)
		return
	if not zone.uneasy or get_tree().paused or Missions.is_done(ends_after):
		return
	_hush_wait -= delta
	if _hush_wait <= 0.0:
		_hush_wait = randf_range(hush_gap.x, hush_gap.y)
		_hush_left = randf_range(hush_seconds.x, hush_seconds.y)


func _duck_wanted() -> float:
	if get_tree().root.disable_3d:
		return SILENT_DB
	if Dialogue.active:
		return talk_db
	var player := get_tree().get_first_node_in_group(&"player")
	var camera := get_viewport().get_camera_3d()
	if player != null and camera != null and not player.is_ancestor_of(camera):
		return film_db
	var music := get_tree().get_first_node_in_group(&"biome_music")
	return boss_db if music != null and music.is_overridden() else 0.0
