extends MissionRow

enum Kind { HERE, OPEN, UNKNOWN, LIT }

const GATE_HEIGHT := 26.0
const GATE_LIFT := 4.0
const GATE_COLORS := {
	Kind.HERE: Color(1, 1, 1),
	Kind.OPEN: Color(0.62, 0.86, 0.92),
	Kind.UNKNOWN: Color(0.62, 0.68, 0.72, 0.5),
	Kind.LIT: Color(0.62, 0.86, 0.92),
}
const LIT_GATE := Color(0.88, 1, 1)
const SHADE := Color(0.02, 0.03, 0.04, 0.55)
const GLOW := { Kind.HERE: 0.4, Kind.OPEN: 0.28, Kind.UNKNOWN: 0.0, Kind.LIT: 0.28 }

@onready var _gate: Control = $Gate
@onready var _glow: TextureRect = $Gate/Glow
@onready var _caption: Label = $Caption

var shrine: Node3D
var kind := Kind.OPEN
var _time := 0.0
var keys_lead := false:
	set(value):
		keys_lead = value
		queue_redraw()


func setup(for_shrine: Node3D, as_kind: Kind, label: String, at: Vector2) -> void:
	shrine = for_shrine
	kind = as_kind
	text = label
	_caption.visible = kind == Kind.HERE
	if kind != Kind.OPEN:
		disabled = true
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind in [Kind.HERE, Kind.LIT]:
		add_theme_color_override(&"font_disabled_color", SELECTED_COLOR)
	size = get_combined_minimum_size()
	position = at - Vector2(size.x / 2.0, 0)
	pivot_offset = Vector2(size.x / 2.0, 0)


func _ready() -> void:
	_gate.draw.connect(_draw_gate)


func _process(delta: float) -> void:
	_time += delta
	var glow: float = 0.85 + 0.15 * sin(_time * 3.0) if selected else GLOW[kind]
	_glow.modulate.a = lerpf(_glow.modulate.a, glow, minf(delta * 10.0, 1.0))
	_gate.queue_redraw()


func marks_choice() -> bool:
	return keys_lead or has_focus() or is_hovered()


func _draw() -> void:
	if marks_choice():
		super()


func _has_point(point: Vector2) -> bool:
	return Rect2(0, -GATE_HEIGHT - GATE_LIFT, size.x, size.y + GATE_HEIGHT + GATE_LIFT).has_point(point)


func _draw_gate() -> void:
	var middle := size.x / 2.0
	if not (has_focus() or is_hovered()):
		var plate := StyleBoxFlat.new()
		plate.bg_color = SHADE if kind != Kind.UNKNOWN else Color(SHADE, 0.2)
		plate.set_corner_radius_all(2)
		plate.bg_color.a *= self_modulate.a
		var plate_size := Vector2(size.x - 20, size.y - 10)
		if _caption.visible:
			plate_size = Vector2(_caption.size.x, size.y + 8)
		_gate.draw_style_box(plate, Rect2(Vector2(middle - plate_size.x / 2.0, 5), plate_size))
	var color: Color = LIT_GATE if selected else GATE_COLORS[kind]
	_draw_torii(Vector2(middle, -GATE_LIFT), GATE_HEIGHT, Color(0.03, 0.05, 0.08, color.a * 0.9), 1.6)
	_draw_torii(Vector2(middle, -GATE_LIFT), GATE_HEIGHT, color, 0.0)


func _draw_torii(foot: Vector2, height: float, color: Color, grow: float) -> void:
	for side in [-1.0, 1.0]:
		_quad(foot, height, color, [Vector2(side * 0.34 - 0.06, 0), Vector2(side * 0.34 + 0.06, 0), Vector2(side * 0.29 + 0.055, -0.8), Vector2(side * 0.29 - 0.055, -0.8)], grow)
	_quad(foot, height, color, [Vector2(-0.44, -0.54), Vector2(0.44, -0.54), Vector2(0.44, -0.64), Vector2(-0.44, -0.64)], grow)
	_quad(foot, height, color, [Vector2(-0.52, -0.8), Vector2(0.52, -0.8), Vector2(0.62, -1.0), Vector2(0.0, -0.93), Vector2(-0.62, -1.0)], grow)


func _quad(foot: Vector2, height: float, color: Color, corners: Array, grow: float) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(foot + corner * height)
	if grow > 0.0:
		points = Geometry2D.offset_polygon(points, grow)[0]
	_gate.draw_colored_polygon(points, color)
	points.append(points[0])
	_gate.draw_polyline(points, color, 0.6, true)
