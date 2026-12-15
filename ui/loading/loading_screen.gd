## Full screen "Loading" overlay with a progress line, shown while Save loads the game in the
## background. Sits above everything and swallows input, so the menu under it can't be used.
## Save adds it to the root, so it stays up across the scene change until close() fades it out.
extends CanvasLayer

const MENU_THEME := preload("res://menu/menu_theme.tres")
const BACK_COLOR := Color(0.067, 0.067, 0.078)
const TRACK_COLOR := Color(1, 1, 1, 0.15)
const BAR_SIZE := Vector2(320, 2)
const LABEL_GAP := 14
## How fast the line catches up with the real progress, per second
const CATCH_UP := 4.0
const FADE_TIME := 0.35

var _screen: Control
var _fill: ColorRect
var _target := 0.0
var _shown := 0.0

func _init() -> void:
	layer = 120
	# Keeps drawing and fading while the game pauses itself (the opening does)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_screen = Control.new()
	_screen.theme = MENU_THEME
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	var back := ColorRect.new()
	back.color = BACK_COLOR
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(back)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", LABEL_GAP)
	center.add_child(column)
	var label := Label.new()
	label.text = "L O A D I N G"
	label.theme_type_variation = &"MenuNote"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var track := ColorRect.new()
	track.color = TRACK_COLOR
	track.custom_minimum_size = BAR_SIZE
	column.add_child(track)
	_fill = ColorRect.new()
	_fill.color = Color.WHITE
	_fill.size = Vector2(0, BAR_SIZE.y)
	track.add_child(_fill)

## Share loaded so far, 0 to 1. The line eases toward it
func set_progress(value: float) -> void:
	_target = clampf(value, _target, 1.0)

func _process(delta: float) -> void:
	_shown = move_toward(_shown, _target, CATCH_UP * delta)
	_fill.size.x = BAR_SIZE.x * _shown

## Keys and buttons go nowhere while loading
func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

## Fade out, then free itself
func close() -> void:
	set_process_input(false)
	var tween := create_tween()
	tween.tween_property(_screen, ^"modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)
