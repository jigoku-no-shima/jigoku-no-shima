## Mission title in the list, on a brush stroke. The one in the corner tracker burns
class_name MissionRow
extends Button

const MARK_RADIUS := 3.0
const MARK_X := 9.0
## Text on the white highlight, from the menu theme
const LIT := Color(0.067, 0.067, 0.078)
const SELECTED_COLOR := Color(1, 1, 1, 1)
const DONE_COLOR := Color(1, 1, 1, 0.55)
const STROKE := Color(0.32, 0.45, 0.55)
const FAINT := Color(0.05, 0.07, 0.095)
const SEAL := Color(0.62, 0.06, 0.05)
const SEAL_TEXT := "\u6e08"
const SEAL_SIZE := 17.0
const TRACKED_RADIUS := 4.5
const TRACKED_RIGHT := 16.0
const TRACKED_WIDTH := 1.5
const INSET := 5.0
const LIGHT_TIME := 0.3
const FLARE := 1.7

var done := false:
	set(value):
		done = value
		_tint()

var selected := false:
	set(value):
		selected = value
		_tint()
		_redraw()

var tracked := false:
	set(value):
		if value == tracked:
			return
		tracked = value
		_light()
		_redraw()

@onready var _ink: Control = get_node_or_null(^"Ink")

var _lighting: Tween

func _ready() -> void:
	if _ink == null:
		return
	StatBar.dress(_ink, _box().size, FAINT)
	_ink.draw.connect(_draw_ink)
	resized.connect(_ink.queue_redraw)
	_light()

func _box() -> Rect2:
	return Rect2(6.0, INSET, size.x - 22.0, size.y - INSET * 2.0)

func _redraw() -> void:
	queue_redraw()
	if _ink != null:
		_ink.queue_redraw()

func _light() -> void:
	if not is_node_ready() or _ink == null:
		return
	if _lighting != null:
		_lighting.kill()
	_burn(0.0)
	if tracked:
		_lighting = create_tween()
		_lighting.tween_method(_burn, 0.2, FLARE, LIGHT_TIME * 0.5)
		_lighting.tween_method(_burn, FLARE, 1.0, LIGHT_TIME)

func _burn(amount: float) -> void:
	_ink.set_instance_shader_parameter(&"fire", amount)

func _draw_ink() -> void:
	if done and not selected:
		return
	_ink.set_instance_shader_parameter(&"box", _box().size)
	_ink.set_instance_shader_parameter(&"paint", STROKE if selected else FAINT)
	StatBar.draw_ink(_ink, _box(), 1.0, 0.0, 0.0, 1.0)

func _draw() -> void:
	var lit := has_focus() or is_hovered()
	if selected and _ink == null:
		draw_colored_polygon(StepMarker.diamond(Vector2(MARK_X, size.y / 2), MARK_RADIUS), LIT if lit else Color.WHITE)
	var right := Vector2(size.x - TRACKED_RIGHT - 8.0, size.y / 2)
	if tracked:
		draw_polyline(StepMarker.diamond(right, TRACKED_RADIUS), LIT if lit else Color.WHITE, TRACKED_WIDTH, true)
	elif done:
		draw_set_transform(right, -0.1)
		draw_rect(Rect2(-Vector2.ONE * SEAL_SIZE / 2.0, Vector2.ONE * SEAL_SIZE), SEAL)
		draw_string(get_theme_font(&"font"), Vector2(-6.0, 4.5), SEAL_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.9, 0.72))

func _tint() -> void:
	if selected:
		add_theme_color_override(&"font_color", SELECTED_COLOR)
	elif done:
		add_theme_color_override(&"font_color", DONE_COLOR)
	else:
		remove_theme_color_override(&"font_color")
