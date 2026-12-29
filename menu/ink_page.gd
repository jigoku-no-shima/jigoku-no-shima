## Ink scroll behind a page of words. Burns open each time it shows
class_name InkPage
extends ColorRect

const OPEN_TIME := 0.55

@onready var _paper := material as ShaderMaterial

var _opening: Tween

func _ready() -> void:
	resized.connect(_fit)
	visibility_changed.connect(_play_open)
	_fit()
	_play_open()

func _fit() -> void:
	_paper.set_shader_parameter(&"size", size)
	_paper.set_shader_parameter(&"from", size / 2.0)

func _play_open() -> void:
	if _opening:
		_opening.kill()
	if not is_visible_in_tree():
		return
	_paper.set_shader_parameter(&"open", 0.0)
	_opening = create_tween()
	_opening.tween_property(_paper, ^"shader_parameter/open", 1.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
