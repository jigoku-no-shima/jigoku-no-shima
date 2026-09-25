class_name SpeechBubble
extends Label3D

var _time_left: float = 0.0
var _tween: Tween

func _ready() -> void:
	visible = false

func say(line: String, duration: float = 3.0) -> void:
	text = line
	_time_left = duration
	visible = true
	_kill_tween()
	modulate.a = 0.0
	outline_modulate.a = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.tween_property(self, "outline_modulate:a", 1.0, 0.2)

func hide_now() -> void:
	_kill_tween()
	_time_left = 0.0
	visible = false

func is_showing() -> bool:
	return visible and _time_left > 0.0

func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_kill_tween()
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "modulate:a", 0.0, 0.3)
		_tween.tween_property(self, "outline_modulate:a", 0.0, 0.3)
		_tween.chain().tween_callback(hide)

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
