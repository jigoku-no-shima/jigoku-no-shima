## Draw a step's diamond beside its text, joined by a line to the steps above and below
class_name StepMarker
extends Control

enum State { DONE, CURRENT, AHEAD }

const RADIUS := 4.5
const CURRENT_RADIUS := 5.5
## Space left between a diamond's tips and the line
const LINE_GAP := 4.0
const DONE_COLOR := Color(1, 1, 1, 0.5)
const AHEAD_COLOR := Color(1, 1, 1, 0.25)
const LINE_LIT := Color(1, 1, 1, 0.4)
const LINE_DIM := Color(1, 1, 1, 0.1)
## Seconds for one ring to spread from the current step and fade
const PULSE_TIME := 1.8
const PULSE_SPREAD := 2.6
const PULSE_COLOR := Color(0.41, 0.82, 0.92)

var state := State.AHEAD
## Line up to the step above. False on the first step
var joins_up := false
## Line down past the bottom, across the gap to the next step. 0 on the last step
var reach_below := 0.0
## Has the player reached the step below? Lights the line down
var lit_below := false

var _pulse := 0.0

## Diamond corners, top first, for drawing filled or as a closed outline
static func diamond(center: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0), center + Vector2(0, -radius)])

func _ready() -> void:
	set_process(state == State.CURRENT)

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta / PULSE_TIME, 1.0)
	queue_redraw()

func _draw() -> void:
	var center := Vector2(_middle_x(), _first_line_middle())
	var radius := CURRENT_RADIUS if state == State.CURRENT else RADIUS
	if joins_up:
		_line(0.0, center.y - radius - LINE_GAP, state != State.AHEAD)
	if reach_below > 0.0:
		_line(center.y + radius + LINE_GAP, size.y + reach_below, lit_below)
	var points := diamond(center, radius)
	match state:
		State.DONE:
			draw_colored_polygon(points, DONE_COLOR)
		State.CURRENT:
			var ring := radius * lerpf(1.0, PULSE_SPREAD, ease(_pulse, 0.4))
			draw_polyline(diamond(center, ring), Color(PULSE_COLOR, 0.8 * (1.0 - _pulse)), 1.0, true)
			draw_colored_polygon(points, Color.WHITE)
		State.AHEAD:
			draw_polyline(points, AHEAD_COLOR, 1.0, true)

func _line(from: float, to: float, lit: bool) -> void:
	if to > from:
		draw_line(Vector2(_middle_x(), from), Vector2(_middle_x(), to), LINE_LIT if lit else LINE_DIM, 1.0)

## Middle of a pixel, so the 1px line stays sharp
func _middle_x() -> float:
	return floorf(size.x / 2) + 0.5

## Middle of the step text's first line, so the diamond sits beside it however far it wraps
func _first_line_middle() -> float:
	var font := get_theme_font(&"font", &"Label")
	return font.get_height(get_theme_font_size(&"font_size", &"Label")) / 2.0
