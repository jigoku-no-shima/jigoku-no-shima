## Boss health bar. A boss can bring its own through Boss.bar: any scene whose root is a BossBar
class_name BossBar
extends Control

const PhaseMarks := preload("res://ui/boss_bar/phase_marks.gd")
const LOCK_TIME := 0.15
const CLANK_TIME := 0.4

@export var paint := Color(0.74, 0.045, 0.1)
@export_group("Sound")
@export var arrive_sound: AudioStream
@export var rage_sound: AudioStream
@export var fall_sound: AudioStream

@onready var _strip: Control = $Strip
@onready var _name: Label = $Words/Name
@onready var _title: Label = $Words/Title

var _health := Color(1.0, 1.0, 0.0)
var _arriving: Tween
var _guarded := false
var _locking: Tween
var _iron := 0.0
var _shaken := 0.0
var _raging := false
var _rage: Tween
var _voice := AudioStreamPlayer.new()
var _marks := PhaseMarks.new()

func _ready() -> void:
	_voice.bus = &"SFX"
	add_child(_voice)
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_marks)
	_strip.set_instance_shader_parameter(&"box", _strip.size)
	_strip.set_instance_shader_parameter(&"paint", paint)
	_strip.resized.connect(func() -> void: _strip.set_instance_shader_parameter(&"box", _strip.size))
	_strip.draw.connect(_draw_strip)

func set_title(text: String) -> void:
	var words := text.split(", ", true, 1)
	_name.text = words[0]
	_title.text = words[1] if words.size() > 1 else ""

func set_phases(borders: PackedFloat32Array) -> void:
	_marks.borders = borders
	_marks.queue_redraw()

func set_health(fraction: float, trail: float, flash: float) -> void:
	var health := Color(fraction, trail, flash)
	if health != _health:
		_health = health
		_strip.queue_redraw()
		_marks.set_health(fraction)

## Play the entrance. Called again if a film or menu cut it short
func arrive() -> void:
	if _arriving != null:
		_arriving.kill()
	_arriving = create_tween()
	_arrive(_arriving)
	_play(arrive_sound)

func has_arrived() -> bool:
	return _arriving != null and not _arriving.is_running()

## Iron straps lie over the red while no blow can hurt the boss
func set_guarded(on: bool) -> void:
	if on == _guarded:
		return
	_guarded = on
	_shake(0.0)
	if _locking != null:
		_locking.kill()
	_locking = create_tween()
	_locking.tween_method(_lock, _iron, 1.0 if on else 0.0, LOCK_TIME)

## The straps jump and slam shut again: that blow did nothing
func clank() -> void:
	if not _guarded:
		return
	if _locking != null:
		_locking.kill()
	_locking = create_tween()
	_locking.tween_method(_rattle, 1.0, 0.0, CLANK_TIME)

func _rattle(left: float) -> void:
	_lock(1.0 + 0.45 * left * absf(cos(left * 9.0)))
	_shake(5.0 * left * sin(left * 40.0))

func _shake(aside: float) -> void:
	_strip.position.x += aside - _shaken
	_shaken = aside

func _lock(amount: float) -> void:
	_iron = amount
	_strip.set_instance_shader_parameter(&"iron", amount)

func set_raging(on: bool) -> void:
	if on == _raging:
		return
	_raging = on
	if _rage != null:
		_rage.kill()
	_rage = create_tween()
	_enrage(_rage, on)
	if on:
		_play(rage_sound)

## Play the ending, then go
func fall() -> void:
	if _arriving != null:
		_arriving.kill()
	set_raging(false)
	var falling := create_tween().set_ignore_time_scale()
	_fall(falling)
	_play(fall_sound)
	falling.tween_callback(queue_free)

func _play(sound: AudioStream) -> void:
	_voice.stream = sound
	if sound != null:
		_voice.play()

func _arrive(tween: Tween) -> void:
	_words_burnt(1.0)
	_strip_drawn(0.0)
	tween.tween_method(_strip_drawn, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(_words_burnt, 1.0, 0.0, 0.6).set_delay(0.15)

func _enrage(tween: Tween, on: bool) -> void:
	var now: Variant = _strip.get_instance_shader_parameter(&"fire")
	tween.tween_method(_heat, 0.0 if now == null else float(now), 1.0 if on else 0.0, 0.5)

func _fall(tween: Tween) -> void:
	tween.tween_interval(0.5)
	tween.tween_method(_words_burnt, 0.0, 1.0, 1.1)
	tween.parallel().tween_property(_strip, ^"modulate:a", 0.0, 0.8).set_delay(0.3)

func _heat(amount: float) -> void:
	_strip.set_instance_shader_parameter(&"fire", amount)

func _strip_drawn(amount: float) -> void:
	_strip.set_instance_shader_parameter(&"drawn", amount)
	_marks.drawn = amount

func _words_burnt(amount: float) -> void:
	_name.set_instance_shader_parameter(&"burnt", amount)
	_title.set_instance_shader_parameter(&"burnt", amount)

func _draw_strip() -> void:
	StatBar.draw_ink(_strip, Rect2(Vector2.ZERO, _strip.size), _health.r, _health.g, _health.b, 1.0)
