## Mission title in the list. A diamond marks the one shown beside it, and a hollow diamond at
## the right end the one in the corner tracker
class_name MissionRow
extends Button

const MARK_RADIUS := 3.0
const MARK_X := 9.0
## Text on the white highlight, from the menu theme
const LIT := Color(0.067, 0.067, 0.078)
const SELECTED_COLOR := Color(1, 1, 1, 1)
const DONE_COLOR := Color(1, 1, 1, 0.38)
const TRACKED_RADIUS := 4.5
const TRACKED_RIGHT := 12.0
const TRACKED_WIDTH := 1.5

var done := false:
	set(value):
		done = value
		_tint()

var selected := false:
	set(value):
		selected = value
		_tint()
		queue_redraw()

var tracked := false:
	set(value):
		tracked = value
		queue_redraw()

func _draw() -> void:
	var lit := has_focus() or is_hovered()
	var ink := LIT if lit else Color.WHITE
	if selected:
		draw_colored_polygon(StepMarker.diamond(Vector2(MARK_X, size.y / 2), MARK_RADIUS), ink)
	if tracked:
		draw_polyline(StepMarker.diamond(Vector2(size.x - TRACKED_RIGHT, size.y / 2), TRACKED_RADIUS), ink, TRACKED_WIDTH, true)

func _tint() -> void:
	if selected:
		add_theme_color_override(&"font_color", SELECTED_COLOR)
	elif done:
		add_theme_color_override(&"font_color", DONE_COLOR)
	else:
		remove_theme_color_override(&"font_color")
