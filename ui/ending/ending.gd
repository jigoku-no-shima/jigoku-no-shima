extends CanvasLayer

const FINAL_MISSION := &"the_truth"

@export var calm_seconds: float = 0.6
@export var fade_seconds: float = 1.2

@onready var _screen: Control = $Screen
@onready var _column: Control = $Screen/Column
@onready var _continue: Button = $Screen/Column/Continue

var _armed := false
var _waiting := false
var _calm := 0.0
var _mouse_mode_before: Input.MouseMode

func _ready() -> void:
	_screen.hide()
	_continue.pressed.connect(_close)
	Missions.changed.connect(_check)
	_arm.call_deferred()

func _arm() -> void:
	_armed = not Missions.is_done(FINAL_MISSION)

func _check() -> void:
	if _armed and Missions.is_done(FINAL_MISSION):
		_armed = false
		_waiting = true

func _process(delta: float) -> void:
	if not _waiting:
		return
	if get_tree().paused or Dialogue.active:
		_calm = 0.0
		return
	_calm += delta
	if _calm >= calm_seconds:
		_waiting = false
		_open()

func _input(event: InputEvent) -> void:
	if not _screen.visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		_close()
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

func _unhandled_input(event: InputEvent) -> void:
	if _screen.visible:
		MenuFocus.on_unhandled_input(event, _column)

func _open() -> void:
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	_screen.modulate.a = 0.0
	_screen.show()
	create_tween().tween_property(_screen, ^"modulate:a", 1.0, fade_seconds)
	_continue.grab_focus()

func _close() -> void:
	if not _screen.visible:
		return
	_screen.hide()
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false
