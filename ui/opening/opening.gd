extends CanvasLayer

const SKIP_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_accept"]
const FILM := "res://cine/opening/film.tscn"
const DAWN := "res://cine/opening/dawn.tscn"
const KeptFilm := preload("res://ui/opening/kept_film.gd")
const ASHORE := 30.45
const STANDS := 38.8
const LAST := 40.0
const FIRST_LOOKS: Array[float] = [1.0, 6.0, 9.4, 12.0, 15.8, 17.8, 19.5, 21.95, 24.0, 28.0]
const HUD_SECONDS := 0.7
const SEA_DB := -13.0
const LONGEST_STEP := 0.25
const DRIFT := 0.1
const RING_WIDTH := 3.0
const RING_TRACK := Color(1, 1, 1, 0.25)

@export var hold_seconds: float = 1.0
@export var fade_seconds: float = 0.8

@onready var _view: TextureRect = $Screen/View
@onready var _black: ColorRect = $Screen/Black
@onready var _skip: Label = $Screen/Skip
@onready var _ring: Control = $Screen/Skip/Ring
@onready var _sea: AudioStreamPlayer = $Sea
@onready var _sounds: AudioStreamPlayer = $Sounds

var _film: SubViewport
var _dawn: Node3D
var _player: Player
var _clock := 0.0
var _warming := 0
var _playing := false
var _loose := false
var _held := 0.0
var _using_pad := false
var _hidden: Array[CanvasLayer] = []
var _fading: Dictionary[CanvasItem, float] = {}
var _flat_before := false


func _ready() -> void:
	if not Save.play_opening:
		queue_free()
		return
	Save.play_opening = false
	_playing = true
	get_tree().paused = true
	_ring.draw.connect(_draw_ring)
	_show_skip()
	_sea.finished.connect(_sea.play)
	_sea.play()
	_flat_before = get_tree().root.disable_3d
	_film = (load(FILM) as PackedScene).instantiate()
	Save.keep_drawing_through(_film)
	add_child(_film)
	Save.keep_drawing()
	_view.texture = _film.get_texture()
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_dawn = (load(DAWN) as PackedScene).instantiate()
		Save.keep_drawing_through(_dawn)
		add_child(_dawn)
		_dawn.begin(_player)
	_hide_layers.call_deferred()


func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_skip()
	if _playing and not _loose:
		get_viewport().set_input_as_handled()


func _show_skip() -> void:
	_skip.text = "Hold %s or %s to skip" % [ControlsMenu.button_name(&"ui_accept", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]


func _draw_ring() -> void:
	var middle := _ring.size / 2.0
	var radius := middle.x - RING_WIDTH
	_ring.draw_arc(middle, radius, 0.0, TAU, 48, RING_TRACK, RING_WIDTH, true)
	if _held > 0.0:
		_ring.draw_arc(middle, radius, -PI / 2.0, TAU * minf(_held / hold_seconds, 1.0) - PI / 2.0, 48, Color.WHITE, RING_WIDTH, true)


func _process(delta: float) -> void:
	if not _playing:
		return
	if _warming < FIRST_LOOKS.size():
		_film.fit(get_tree().root.size)
		_film.seek(FIRST_LOOKS[_warming])
		_warming += 1
		if _warming == FIRST_LOOKS.size() and _dawn != null:
			_dawn.lay_wash()
			_player.smooth_camera_now()
	else:
		seek(_clock)
		_clock += minf(delta, LONGEST_STEP)
		_match_sound(delta)
		if _clock >= STANDS and _dawn != null and not _loose:
			_let_go()
	var holding := false
	for action in SKIP_ACTIONS:
		holding = holding or Input.is_action_pressed(action)
	_held = _held + delta if holding else 0.0
	_ring.queue_redraw()
	if _held >= hold_seconds and not _loose:
		_cut_short()
	elif _clock >= LAST:
		_finish()


func _match_sound(delta: float) -> void:
	var late := AudioServer.get_output_latency()
	if _clock + late > _sounds.stream.get_length() - DRIFT:
		return
	if not _sounds.playing:
		_sounds.play(_clock + late)
		return
	var gap := _sounds.get_playback_position() - late - _clock
	if absf(gap) > DRIFT:
		_sounds.seek(_clock + late)
	else:
		_clock += gap * minf(delta * 2.0, 1.0)


func seek(t: float) -> void:
	_clock = t
	var ashore := t >= ASHORE and _dawn != null
	get_tree().root.disable_3d = not ashore
	_view.visible = not ashore
	_film.render_target_update_mode = SubViewport.UPDATE_DISABLED if ashore else SubViewport.UPDATE_ALWAYS
	if _loose:
		_dawn.follow_hero(t)
	elif ashore:
		_dawn.enter()
		_dawn.seek(t)
	else:
		_film.fit(get_tree().root.size)
		_film.seek(t)
	_black.modulate.a = _darkness(t)
	_sea.volume_db = SEA_DB + linear_to_db(_loudness(t))
	_skip.modulate.a = 1.0 - smoothstep(STANDS - 1.0, STANDS - 0.5, t)
	if not _loose:
		_fade_hud(smoothstep(STANDS - HUD_SECONDS, STANDS - 0.05, t))


func _darkness(t: float) -> float:
	var lift := 1.0 - smoothstep(0.15, 1.3, t)
	var hit := float(t >= 22.2) * (1.0 - smoothstep(22.7, 23.7, t))
	var taken := smoothstep(29.75, 30.35, t) * (1.0 - smoothstep(30.75, 31.9, t))
	return clampf(maxf(maxf(lift, hit), taken), 0.0, 1.0)


func _loudness(t: float) -> float:
	var above := lerpf(0.45, 1.0, smoothstep(5.0, 14.0, t))
	if t >= 22.2:
		above = 0.1
	return lerpf(above, 0.6, smoothstep(30.4, 31.8, t)) * (1.0 - smoothstep(LAST - 2.0, LAST, t)) + 0.0001


func _cut_short() -> void:
	_playing = false
	var tween := create_tween()
	tween.tween_property(_black, ^"modulate:a", 1.0, fade_seconds * 0.4)
	tween.parallel().tween_property(_skip, ^"modulate:a", 0.0, fade_seconds * 0.4)
	tween.parallel().tween_property(_sea, ^"volume_db", -40.0, fade_seconds * 0.4)
	tween.parallel().tween_property(_sounds, ^"volume_db", -40.0, fade_seconds * 0.4)
	await tween.finished
	_restore()
	_view.hide()
	tween = create_tween()
	tween.tween_property(_black, ^"modulate:a", 0.0, fade_seconds * 0.6)
	await tween.finished
	get_tree().paused = false
	_keep_shaders()
	queue_free()


func _let_go() -> void:
	_loose = true
	_dawn.let_go()
	_show_hud()
	get_tree().paused = false


func _finish() -> void:
	_playing = false
	_restore()
	if not _loose:
		get_tree().paused = false
	_keep_shaders()
	queue_free()


func _restore() -> void:
	get_tree().root.disable_3d = _flat_before
	if _dawn != null and is_instance_valid(_player) and _player.is_inside_tree():
		_dawn.leave()
	_show_hud()


## Freeing a shader waits for its pipelines, which froze a first launch for seconds
func _keep_shaders() -> void:
	var kept := KeptFilm.new()
	kept.name = "KeptFilm"
	_view.texture = null
	_film.size = Vector2i(2, 2)
	for part: Node in [_film, _dawn]:
		if part != null:
			remove_child(part)
			kept.parts.append(part)
	get_parent().add_child(kept)


func _show_hud() -> void:
	for item in _fading:
		if is_instance_valid(item):
			item.modulate.a = _fading[item]
	_fading.clear()
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()


func _exit_tree() -> void:
	if _playing or not _hidden.is_empty():
		_playing = false
		_restore()


func _hide_layers() -> void:
	if not _playing or _player == null:
		return
	var layers: Array[Node] = get_parent().find_children("*", "CanvasLayer", true, false)
	layers.append(Dialogue)
	for node in layers:
		var layer := node as CanvasLayer
		if layer != null and layer != self and layer.visible:
			layer.hide()
			_hidden.append(layer)


func _fade_hud(amount: float) -> void:
	if amount <= 0.0:
		return
	for layer in _hidden:
		if is_instance_valid(layer) and not layer.visible:
			layer.show()
			for child in layer.get_children():
				var item := child as CanvasItem
				if item != null:
					_fading[item] = item.modulate.a
	for item in _fading:
		if not is_instance_valid(item):
			continue
		item.modulate.a = _fading[item] * amount
