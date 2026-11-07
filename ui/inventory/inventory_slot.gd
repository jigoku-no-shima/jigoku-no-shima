## One grid slot: a button holding one stack. Hands mouse presses to the screen
class_name InventorySlot
extends Button

signal mouse_pressed(index: int, button: MouseButton, double: bool)
signal mouse_released(index: int, button: MouseButton)

const OFF_HAND := &"left_hand"
const BOTH_HANDS := &"both_hands"
const HANDS: Array[StringName] = [&"right_hand", OFF_HAND, BOTH_HANDS]
const BAR_INSET := 6.0
const KEY_GAP := 4.0

@onready var _count: Label = $Count
@onready var _key: Label = $Key
@onready var _left_bar: ColorRect = $Hands/Left
@onready var _right_bar: ColorRect = $Hands/Right
@onready var _worn_bar: ColorRect = $Worn

var index: int = -1

## Show a stack less any copies carried off it. Blank if nothing is left, count hidden if 1
func show_stack(entry: Dictionary, carried: int = 0) -> void:
	var left: int = entry.get("count", 0) - carried
	if left <= 0:
		text = ""
		icon = null
		tooltip_text = ""
		_count.text = ""
		return
	var item := Items.get_item(entry["id"])
	icon = item.icon
	text = "" if item.icon else item.display_name
	tooltip_text = item.display_name
	_count.text = str(left) if left > 1 else ""

## Show key number in top left corner
func show_key(number: int) -> void:
	_key.text = str(number)
	_key.show()

## Show bottom bar for hand holding slot, top bar if worn, outline if highlighted. Not equipped? No bar
func mark(equip_slot: StringName, highlighted: bool) -> void:
	_left_bar.visible = equip_slot == OFF_HAND or equip_slot == BOTH_HANDS
	_right_bar.visible = equip_slot in HANDS and equip_slot != OFF_HAND
	_worn_bar.visible = equip_slot != &"" and equip_slot not in HANDS
	_worn_bar.offset_left = BAR_INSET
	if _key.visible:
		var key_font := _key.get_theme_font(&"font")
		var key_width := key_font.get_string_size(_key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _key.get_theme_font_size(&"font_size")).x
		_worn_bar.offset_left = _key.offset_left + key_width + KEY_GAP
	for state: StringName in [&"normal", &"hover"]:
		remove_theme_stylebox_override(state)
		if not highlighted:
			continue
		var style := get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.border_color = get_theme_color(&"highlight_border")
		style.set_border_width_all(2)
		add_theme_stylebox_override(state, style)

## Faded copy of this slot showing amount and its hand bars, to ride the cursor
func picked_copy(amount: int) -> Control:
	var copy := duplicate(0) as Button
	copy.focus_mode = FOCUS_NONE
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.size = size
	copy.modulate.a = 0.85
	var style := get_theme_stylebox(&"normal").duplicate() as StyleBoxFlat
	# Lay slot look over panel colour so copy hides text under it
	style.bg_color = (get_theme_stylebox(&"panel", &"PanelContainer") as StyleBoxFlat).bg_color.blend(style.bg_color)
	copy.add_theme_stylebox_override(&"normal", style)
	(copy.get_node(^"Count") as Label).text = str(amount) if amount > 1 else ""
	copy.get_node(^"Key").hide()
	return copy

## Hand left and right mouse to the screen. Keyboard accept still presses the button
func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or (mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT):
		return
	accept_event()
	if mb.pressed:
		mouse_pressed.emit(index, mb.button_index, mb.double_click)
	else:
		mouse_released.emit(index, mb.button_index)
