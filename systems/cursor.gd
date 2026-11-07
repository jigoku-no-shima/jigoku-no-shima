extends Node

const SVG := preload("res://menu/cursor.svg")
const BASE_PX := 32
const BASE_TIP := 2
const BASE_DPI := 96.0
const MIN_PX := 16
const MAX_PX := 128

var _screen := -1
var _dpi := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply()


func _process(_delta: float) -> void:
	if DisplayServer.window_get_current_screen() != _screen:
		_apply()


static func size_for(dpi: int) -> int:
	return clampi(roundi(BASE_PX * dpi / BASE_DPI), MIN_PX, MAX_PX)


static func tip_for(px: int) -> Vector2i:
	var tip := floori(BASE_TIP * px / float(BASE_PX))
	return Vector2i(tip, tip)


static func render(px: int) -> Image:
	var image := Image.new()
	if image.load_svg_from_string(SVG.get_source(), px / float(BASE_PX)) != OK:
		return null
	return image


func _apply() -> void:
	_screen = DisplayServer.window_get_current_screen()
	var dpi := DisplayServer.screen_get_dpi(_screen)
	if dpi == _dpi:
		return
	_dpi = dpi
	var px := size_for(dpi)
	var image := render(px)
	if image == null:
		push_error("Cursor: could not draw %s" % SVG.resource_path)
		return
	Input.set_custom_mouse_cursor(image, Input.CURSOR_ARROW, Vector2(tip_for(px)))
