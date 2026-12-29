## Enma's judgment scroll: unrolls, is stamped with his seal, and burns away with his health
extends BossBar

const STAMP_SCALE := 2.6
const STAMP_TURN := -0.07
const SHAKE := 5.0

@export var stamp_sound: AudioStream

@onready var _seal: Control = $Seal

var _home := Vector2.ZERO

func _ready() -> void:
	super._ready()
	_home = _strip.position
	_seal.pivot_offset = _seal.size / 2.0
	_seal.rotation = STAMP_TURN
	_seal.draw.connect(_draw_seal)

func _arrive(tween: Tween) -> void:
	_words_burnt(1.0)
	_strip_drawn(0.0)
	_seal_burnt(0.0)
	_seal.modulate.a = 0.0
	_strip.modulate.a = 0.0
	tween.tween_property(_strip, ^"modulate:a", 1.0, 0.15)
	tween.tween_method(_strip_drawn, 0.0, 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_method(_words_burnt, 1.0, 0.0, 0.8).set_delay(0.3)
	tween.tween_callback(_raise_seal)
	tween.tween_property(_seal, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_seal, ^"modulate:a", 1.0, 0.1)
	tween.tween_callback(_play.bind(stamp_sound))
	tween.tween_method(_quake, 1.0, 0.0, 0.35)

func _enrage(tween: Tween, on: bool) -> void:
	if not on:
		super._enrage(tween, on)
		return
	_raise_seal()
	_seal.modulate.a = 1.0
	tween.tween_property(_seal, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_method(_heat, 0.0, 1.0, 0.45)
	tween.parallel().tween_method(_quake, 1.6, 0.0, 0.5)

func _fall(tween: Tween) -> void:
	tween.tween_method(_quake, 1.6, 0.0, 0.4)
	tween.tween_method(_words_burnt, 0.0, 1.0, 1.0)
	tween.parallel().tween_method(_seal_burnt, 0.0, 1.0, 1.1).set_delay(0.35)
	tween.parallel().tween_property(_strip, ^"modulate:a", 0.0, 0.7).set_delay(0.5)

func _heat(amount: float) -> void:
	super._heat(amount)
	_seal.set_instance_shader_parameter(&"hot", amount)
	_name.set_instance_shader_parameter(&"hot", amount)

func _raise_seal() -> void:
	_seal.scale = Vector2.ONE * STAMP_SCALE

func _seal_burnt(amount: float) -> void:
	_seal.set_instance_shader_parameter(&"burnt", amount)

func _quake(strength: float) -> void:
	_strip.position = _home + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * SHAKE * strength

func _draw_seal() -> void:
	_seal.draw_rect(Rect2(Vector2.ZERO, _seal.size).grow(StatBar.PAD), Color.WHITE)
