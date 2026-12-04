## Mission title in the list. A diamond marks the one shown beside it
class_name MissionRow
extends Button

const MARK_RADIUS := 3.0
const MARK_X := 9.0
## Text on the white highlight, from the menu theme
const LIT := Color(0.067, 0.067, 0.078)
const SELECTED_COLOR := Color(1, 1, 1, 1)
const DONE_COLOR := Color(1, 1, 1, 0.38)

var done := false:
	set(value):
		done = value
		_tint()

var selected := false:
	set(value):
		selected = value
		_tint()
		queue_redraw()

func _draw() -> void:
	if not selected:
		return
	var lit := has_focus() or is_hovered()
	draw_colored_polygon(StepMarker.diamond(Vector2(MARK_X, size.y / 2), MARK_RADIUS), LIT if lit else Color.WHITE)

func _tint() -> void:
	if selected:
		add_theme_color_override(&"font_color", SELECTED_COLOR)
	elif done:
		add_theme_color_override(&"font_color", DONE_COLOR)
	else:
		remove_theme_color_override(&"font_color")
