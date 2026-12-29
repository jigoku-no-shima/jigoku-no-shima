## One grid slot: a button holding one stack. Hands mouse presses to the screen
class_name InventorySlot
extends Button

signal mouse_pressed(index: int, button: MouseButton, double: bool)
signal quick_pressed(index: int)
signal mouse_released(index: int, button: MouseButton)

const OFF_HAND := &"left_hand"
const BOTH_HANDS := &"both_hands"
const HANDS: Array[StringName] = [&"right_hand", OFF_HAND, BOTH_HANDS]
const BAR_INSET := 6.0
const KEY_GAP := 4.0
const LOOK := preload("res://ui/hud/ink_slot.tres")
const LIGHT_TIME := 0.3
## Fire leaps this high when a slot is chosen, then settles at 1
const FLARE := 1.7
const WAIT_SHADE := Color(0.03, 0.03, 0.045, 0.62)
const WAIT_INSET := 4.0
const FAINT := 0.28
const ICON_COLORS: Array[StringName] = [&"icon_normal_color", &"icon_hover_color", &"icon_focus_color", &"icon_pressed_color", &"icon_hover_pressed_color"]

@onready var _ink: Control = $Ink
@onready var _count: Label = $Count
@onready var _key: Label = $Key
@onready var _left_bar: ColorRect = $Hands/Left
@onready var _right_bar: ColorRect = $Hands/Right
@onready var _worn_bar: ColorRect = $Worn

var index: int = -1
## No frame until it is chosen
var bare := false
var _highlighted := false
var _lit := false
var _lighting: Tween
var _shade: ColorRect

func _ready() -> void:
	_ink.material = LOOK
	_ink.draw.connect(_draw_ink)
	draw.connect(_ink.queue_redraw)

func _draw_ink() -> void:
	var box := get_theme_stylebox(&"hover" if is_hovered() else &"normal") as StyleBoxFlat
	if box != null:
		var plain := bare and not is_hovered() and not _highlighted and not has_focus(true)
		_ink.set_instance_shader_parameter(&"wash", box.bg_color)
		_ink.set_instance_shader_parameter(&"line", box.border_color.a)
		_ink.self_modulate.a = 0.0 if plain else 1.0
	_ink.set_instance_shader_parameter(&"box", size)
	_ink.set_instance_shader_parameter(&"seed", float(get_index() % 7) * 13.7)
	_light(_highlighted or has_focus(true))
	_ink.draw_rect(Rect2(Vector2.ZERO, size).grow(StatBar.PAD), Color.WHITE)

func _light(on: bool) -> void:
	if on == _lit:
		return
	_lit = on
	if _lighting != null:
		_lighting.kill()
	if not on:
		_burn(0.0)
		return
	_lighting = create_tween()
	_lighting.tween_method(_burn, 0.3, FLARE, LIGHT_TIME * 0.35)
	_lighting.tween_method(_burn, FLARE, 1.0, LIGHT_TIME)

func _burn(amount: float) -> void:
	_ink.set_instance_shader_parameter(&"fire", amount)

func highlight(on: bool) -> void:
	if on != _highlighted:
		_highlighted = on
		_ink.queue_redraw()

func is_highlighted() -> bool:
	return _highlighted

## Show a stack less any copies carried off it. Blank if nothing is left, count hidden if 1
func show_stack(entry: Dictionary, carried: int = 0) -> void:
	var left: int = entry.get("count", 0) - carried
	if left <= 0:
		text = ""
		icon = null
		_count.text = ""
		return
	var item := Items.get_item(entry["id"])
	icon = item.icon
	text = "" if item.icon else item.display_name
	_count.text = str(left) if left > 1 else ""

## Dark cover over the item that drains away in this many seconds
func show_wait(seconds: float, part: float = 1.0) -> void:
	if is_instance_valid(_shade):
		_shade.queue_free()
	if seconds <= 0.0:
		return
	var shade := ColorRect.new()
	_shade = shade
	shade.color = WAIT_SHADE
	shade.process_mode = PROCESS_MODE_PAUSABLE
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(WAIT_INSET))
	shade.offset_top = lerpf(size.y - WAIT_INSET, WAIT_INSET, part)
	var drain := shade.create_tween()
	drain.tween_property(shade, ^"offset_top", size.y - WAIT_INSET, seconds)
	drain.tween_callback(shade.queue_free)

## Show key number in top left corner
func show_key(number: int) -> void:
	_key.text = str(number)
	_key.show()

## Show bottom bar for hand holding slot, top bar if worn, fire if highlighted. Not equipped? No bar
func mark(equip_slot: StringName, highlighted: bool) -> void:
	_left_bar.visible = equip_slot == OFF_HAND or equip_slot == BOTH_HANDS
	_right_bar.visible = equip_slot in HANDS and equip_slot != OFF_HAND
	_worn_bar.visible = equip_slot != &"" and equip_slot not in HANDS
	_worn_bar.offset_left = BAR_INSET
	if _key.visible:
		var key_font := _key.get_theme_font(&"font")
		var key_width := key_font.get_string_size(_key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _key.get_theme_font_size(&"font_size")).x
		_worn_bar.offset_left = _key.offset_left + key_width + KEY_GAP
	_highlighted = highlighted
	_ink.queue_redraw()

## Faded copy of this slot's item showing amount and its hand bars, without the slot box, to ride the cursor
func picked_copy(amount: int) -> Control:
	var copy := duplicate(0) as Button
	copy.focus_mode = FOCUS_NONE
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.size = size
	copy.modulate.a = 0.85
	set_faint(copy, false)
	copy.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	show_copy_count(copy, amount)
	copy.get_node(^"Key").hide()
	copy.get_node(^"Ink").hide()
	return copy

## Pale picture of something worn. Its place in the bag stays taken
static func set_faint(slot: Control, on: bool) -> void:
	for color in ICON_COLORS:
		if on:
			slot.add_theme_color_override(color, Color(1.0, 1.0, 1.0, FAINT))
		else:
			slot.remove_theme_color_override(color)
	for bar: CanvasItem in [slot.get_node(^"Worn"), slot.get_node(^"Hands")]:
		bar.modulate.a = 0.45 if on else 1.0

static func show_copy_count(copy: Control, amount: int) -> void:
	(copy.get_node(^"Count") as Label).text = str(amount) if amount > 1 else ""

## Hand left and right mouse to the screen. Keyboard accept still presses the button
func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or (mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT):
		return
	accept_event()
	if mb.pressed and mb.shift_pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		quick_pressed.emit(index)
	elif mb.pressed:
		mouse_pressed.emit(index, mb.button_index, mb.double_click)
	else:
		mouse_released.emit(index, mb.button_index)
