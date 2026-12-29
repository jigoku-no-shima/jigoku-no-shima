## Somebody the hero was bringing home is lost: who, why and where to start again
extends CanvasLayer

## Nothing of the world shows for a moment
signal covered
signal closed

const DRAIN := 0.55
const SWEEP := 0.4
const PART := 0.5
const WORDS := 0.35
const BUTTON_AFTER := 0.9

@onready var _screen: Control = $Screen
@onready var _ink: ColorRect = $Screen/Ink
@onready var _column: Control = $Screen/Column
@onready var _mission: Label = $Screen/Column/Mission
@onready var _what: Label = $Screen/Column/What
@onready var _why: Label = $Screen/Column/Why
@onready var _picture: Control = $Screen/Column/Place/Picture
@onready var _place: Control = $Screen/Column/Place
@onready var _next: Label = $Screen/Column/Next
@onready var _again: Button = $Screen/Column/Again
@onready var _sound: AudioStreamPlayer = $Sound

var _tween: Tween
var _waiting := false
var _mouse_mode_before: Input.MouseMode


func _ready() -> void:
	hide()
	_ink.resized.connect(_fit)
	_fit()
	_again.pressed.connect(_on_again)


func is_showing() -> bool:
	return visible


func play(popup: Dictionary) -> void:
	var lines := String(popup["text"]).split("\n", true, 1)
	_mission.text = popup.get("heading", "")
	_mission.visible = _mission.text != ""
	_what.text = lines[0]
	_why.text = lines[1] if lines.size() > 1 else ""
	_why.visible = _why.text != ""
	_next.text = popup.get("note", "")
	_next.visible = _next.text != ""
	_picture.show_place(StringName(str(popup.get("picture", ""))), PackedVector4Array())
	_place.visible = _picture.visible
	for part: StringName in [&"drain", &"sweep", &"part"]:
		_set_ink(0.0, part)
	_column.modulate.a = 0.0
	_again.modulate.a = 0.0
	_again.focus_mode = Control.FOCUS_NONE
	_waiting = false
	show()
	_mouse_mode_before = Input.get_mouse_mode()
	get_tree().paused = true
	_sound.play()
	_tween = create_tween()
	_tween.tween_method(_set_ink.bind(&"drain"), 0.0, 1.0, DRAIN)
	_tween.tween_method(_set_ink.bind(&"sweep"), 0.0, 1.0, SWEEP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(covered.emit)
	_tween.tween_interval(0.06)
	_tween.tween_method(_set_ink.bind(&"part"), 0.0, 1.0, PART).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_column, ^"modulate:a", 1.0, WORDS).set_delay(0.12)
	_tween.tween_interval(BUTTON_AFTER)
	_tween.tween_callback(_wait)
	_tween.tween_property(_again, ^"modulate:a", 1.0, 0.25)


func stop() -> void:
	if not visible:
		return
	_tween.kill()
	_waiting = false
	hide()
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false


func _wait() -> void:
	_waiting = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_again.focus_mode = Control.FOCUS_ALL
	_again.grab_focus()


func _on_again() -> void:
	if not _waiting:
		return
	stop()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _waiting:
		MenuFocus.on_input(event, get_viewport())
	else:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	MenuFocus.on_unhandled_input(event, _screen)
	get_viewport().set_input_as_handled()


func _fit() -> void:
	_set_ink(_ink.size, &"size")


func _set_ink(value: Variant, part: StringName) -> void:
	(_ink.material as ShaderMaterial).set_shader_parameter(part, value)
