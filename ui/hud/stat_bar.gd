## See-through player bar: soft back, fill, faint edge, and a pale chip that drains after a loss
## so the player sees how much went
class_name StatBar
extends Control

const BACK := Color(0.047, 0.047, 0.059, 0.32)
const EDGE := Color(1.0, 1.0, 1.0, 0.12)
const CHIP := Color(0.949, 0.863, 0.651, 0.7)
## Fill is see-through too, so the bar sits lightly over the world
const FILL_ALPHA := 0.78
const RADIUS := 3
const CHIP_DELAY := 0.4
const CHIP_DRAIN := 0.8
const FLASH_TIME := 0.15
const HURT_TINT := Color(1.0, 0.85, 0.8)

@export var fill_color := Color(0.8, 0.067, 0.0)
## Show the chip and flash on a loss. Off for bars that drain all the time, like stamina
@export var chip := true

var _fraction := 1.0
var _current := -1.0
var _chip := 1.0
var _chip_wait := 0.0
var _flash := 0.0
var _back := _style(BACK, RADIUS, RADIUS)
var _fill := _style(Color.WHITE, RADIUS, RADIUS)
# Only its right end is rounded, since it carries on from the fill
var _chip_box := _style(CHIP, 0, RADIUS)
var _edge := _style(Color.TRANSPARENT, RADIUS, RADIUS)

func _ready() -> void:
	_edge.draw_center = false
	_edge.set_border_width_all(1)
	_edge.border_color = EDGE
	set_process(false)

func set_values(current: float, maximum: float) -> void:
	var fraction := clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	if chip and _current >= 0.0 and current < _current:
		_chip = maxf(_chip, _fraction)
		_chip_wait = CHIP_DELAY
		_flash = FLASH_TIME
		set_process(true)
	_current = current
	_fraction = fraction
	_chip = maxf(_chip, fraction) if chip and is_processing() else fraction
	queue_redraw()

func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_chip_wait -= delta
	if _chip_wait <= 0.0:
		_chip = move_toward(_chip, _fraction, CHIP_DRAIN * delta)
	if _flash <= 0.0 and is_equal_approx(_chip, _fraction):
		_chip = _fraction
		set_process(false)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(_back, rect)
	var inner := rect.grow(-1.0)
	var filled := inner.size.x * _fraction
	var chip_end := inner.size.x * _chip
	if chip_end - filled >= 1.0:
		draw_style_box(_chip_box, Rect2(inner.position + Vector2(filled, 0), Vector2(chip_end - filled, inner.size.y)))
	if filled >= 1.0:
		var color := fill_color.lerp(HURT_TINT, 0.6) if _flash > 0.0 else fill_color
		_fill.bg_color = Color(color, FILL_ALPHA)
		draw_style_box(_fill, Rect2(inner.position, Vector2(filled, inner.size.y)))
	draw_style_box(_edge, rect)

static func _style(color: Color, left_radius: int, right_radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = left_radius
	box.corner_radius_bottom_left = left_radius
	box.corner_radius_top_right = right_radius
	box.corner_radius_bottom_right = right_radius
	return box
