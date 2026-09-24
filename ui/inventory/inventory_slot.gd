## One grid slot: a button holding one stack. Hands mouse presses to the screen
class_name InventorySlot
extends Button

signal mouse_pressed(index: int, button: MouseButton, double: bool)
signal mouse_released(index: int, button: MouseButton)

@onready var _count: Label = $Count

var index: int = -1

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
	text = item.display_name
	_count.text = str(left) if left > 1 else ""

## Faded copy of this slot showing amount, to ride the cursor
func picked_copy(amount: int) -> Control:
	var copy := duplicate(0) as Button
	copy.focus_mode = FOCUS_NONE
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.size = size
	copy.modulate.a = 0.85
	(copy.get_node(^"Count") as Label).text = str(amount) if amount > 1 else ""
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
