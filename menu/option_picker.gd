## Choice between two arrows. Left and right step and wrap, accept steps forward
class_name OptionPicker
extends HBoxContainer

signal changed(index: int)

const ARROW := preload("res://menu/picker_arrow.svg")
const ARROW_LIT := preload("res://menu/picker_arrow_lit.svg")

## Choice names, shown one at a time
var options: PackedStringArray = []
var index: int = 0

@onready var _left: TextureButton = $Left
@onready var _right: TextureButton = $Right
@onready var _value: Label = $Value

func _ready() -> void:
	_left.pressed.connect(step.bind(-1))
	_right.pressed.connect(step.bind(1))
	focus_entered.connect(_light.bind(true))
	focus_exited.connect(_light.bind(false))

## Show choice i without emitting changed
func select(i: int) -> void:
	index = i
	_value.text = options[i] if i >= 0 and i < options.size() else ""

## Move choice by step, wrapping at both ends, then emit changed
func step(by: int) -> void:
	if options.is_empty():
		return
	select(posmod(index + by, options.size()))
	changed.emit(index)
	Dialogue.sounds.confirm()

## Left and right step, accept steps forward. Held key or stick steps once
func _gui_input(event: InputEvent) -> void:
	for action: StringName in [&"ui_left", &"ui_right", &"ui_accept"]:
		if event.is_action_pressed(action, true):
			# Take held presses too, or focus moves on to neighbour
			accept_event()
			if _first_press(event, action):
				step(-1 if action == &"ui_left" else 1)
			return

## True if first press, not key echo or already tilted stick
func _first_press(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return Input.is_action_just_pressed_by_event(action, event)
	return not event.is_echo()

## Light arrows and choice while focused. Hover lights one arrow on its own
func _light(on: bool) -> void:
	var texture := ARROW_LIT if on else ARROW
	_left.texture_normal = texture
	_right.texture_normal = texture
	if on:
		_value.add_theme_color_override(&"font_color", Color.WHITE)
	else:
		_value.remove_theme_color_override(&"font_color")
