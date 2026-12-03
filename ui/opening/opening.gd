extends CanvasLayer

const SKIP_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_accept"]

@export var hold_seconds: float = 1.0
@export var fade_seconds: float = 0.8

@onready var _screen: Control = $Screen
@onready var _video: VideoStreamPlayer = $Screen/Video
@onready var _fill: Control = $Screen/Skip/Fill
@onready var _sea: AudioStreamPlayer = $Sea

var _playing := false
var _held := 0.0

func _ready() -> void:
	if not Save.play_opening:
		queue_free()
		return
	Save.play_opening = false
	_playing = true
	get_tree().paused = true
	_fill.scale.x = 0.0
	_video.finished.connect(_finish)
	_sea.finished.connect(_sea.play)
	_video.play()
	_sea.play()

func _input(_event: InputEvent) -> void:
	if _playing:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _playing:
		return
	var holding := false
	for action in SKIP_ACTIONS:
		holding = holding or Input.is_action_pressed(action)
	_held = _held + delta if holding else 0.0
	_fill.scale.x = clampf(_held / hold_seconds, 0.0, 1.0)
	if _held >= hold_seconds:
		_finish()

func _finish() -> void:
	if not _playing:
		return
	_playing = false
	_video.paused = true
	var tween := create_tween().set_parallel()
	tween.tween_property(_screen, ^"modulate:a", 0.0, fade_seconds)
	tween.tween_property(_sea, ^"volume_db", -40.0, fade_seconds)
	await tween.finished
	get_tree().paused = false
	queue_free()
