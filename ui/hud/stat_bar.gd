## Brush stroke bar. A loss leaves a pale trail that catches up, a gain glows, and its length follows the maximum
class_name StatBar
extends Control

const LOOK := preload("res://ui/hud/ink_bar.tres")
## Room around a bar for its splash and fire, same as PAD in ink.gdshaderinc
const PAD := 28.0
const CHIP_DELAY := 0.4
const CHIP_DRAIN := 0.8
const FLASH_TIME := 0.35
const LENGTH_PER_POINT := 2.2
const LENGTHS := Vector2(150.0, 440.0)
const GROW_SPEED := 90.0
const FILL_SPEED := 2.5
const GLOW_TIME := 0.5
const GLOW_SPEED := 3.0
const MEND_GLOW := 0.4
const LOW := 0.3
const SAME := 0.00001

@export var fill_color := Color(0.78, 0.05, 0.11)
## Show the trail, flash and glow. Off for bars that drain all the time, like stamina
@export var chip := true

## A low flame instead of the full glow, for health that comes back slowly
var mending := false

var _fraction := 1.0
var _shown := 1.0
var _current := -1.0
var _chip := 1.0
var _chip_wait := 0.0
var _flash := 0.0
var _glow := 0.0
var _glow_left := 0.0
var _length := 0.0

func _ready() -> void:
	dress(self, size, fill_color)
	set_process(false)

func set_values(current: float, maximum: float) -> void:
	var fraction := clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	var first := _current < 0.0
	_length = clampf(maximum * LENGTH_PER_POINT, LENGTHS.x, LENGTHS.y)
	if first:
		custom_minimum_size.x = _length
	elif chip and fraction < _fraction - SAME:
		_chip = maxf(_chip, _shown)
		_chip_wait = CHIP_DELAY
		_flash = 1.0
	elif chip and not mending and fraction > _fraction + SAME:
		_glow_left = GLOW_TIME
	_current = current
	_fraction = fraction
	if first or not chip or fraction < _shown:
		_shown = fraction
	if first or not chip:
		_chip = fraction
	set_instance_shader_parameter(&"low", 1.0 if chip and fraction > 0.0 and fraction <= LOW else 0.0)
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	_flash = maxf(_flash - delta / FLASH_TIME, 0.0)
	_glow_left = maxf(_glow_left - delta, 0.0)
	_glow = move_toward(_glow, 1.0 if _glow_left > 0.0 else MEND_GLOW if mending else 0.0, GLOW_SPEED * delta)
	set_instance_shader_parameter(&"fire", _glow)
	_shown = move_toward(_shown, _fraction, FILL_SPEED * delta)
	_chip_wait -= delta
	if _chip_wait <= 0.0:
		_chip = move_toward(_chip, _shown, CHIP_DRAIN * delta)
	_chip = maxf(_chip, _shown)
	custom_minimum_size.x = move_toward(custom_minimum_size.x, _length, GROW_SPEED * delta)
	if _flash <= 0.0 and _glow <= 0.0 and _glow_left <= 0.0 and _shown == _fraction and _chip == _shown and custom_minimum_size.x == _length:
		set_process(false)
	queue_redraw()

func _draw() -> void:
	set_instance_shader_parameter(&"box", size)
	draw_ink(self, Rect2(Vector2.ZERO, size), _shown, _chip, _flash, 1.0)

static func dress(canvas: CanvasItem, box: Vector2, paint: Color) -> void:
	canvas.material = LOOK
	canvas.set_instance_shader_parameter(&"box", box)
	canvas.set_instance_shader_parameter(&"paint", paint)

## The shader reads fill, trail and flash from the color, so many bars on one canvas stay one draw
static func draw_ink(canvas: CanvasItem, rect: Rect2, fill: float, trail: float, flash: float, alpha: float) -> void:
	canvas.draw_rect(rect.grow(PAD), Color(fill, trail, flash, alpha))
