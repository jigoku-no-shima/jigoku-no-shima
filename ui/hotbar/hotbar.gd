## Bag's bottom row on screen. Keys equip, scroll and D-pad move highlight
class_name Hotbar
extends CanvasLayer

const SIZE := 5
const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
const KEY_ACTIONS: Array[StringName] = [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5"]
const EQUIPPED_FILL := Color(0.36, 0.36, 0.44, 1)
const OFF_HAND_FILL := Color(0.44, 0.38, 0.28, 1)
const OFF_HAND := &"left_hand"
const HIGHLIGHT_BORDER := Color(1, 1, 1, 1)
const CARRYING_ALPHA := 0.4
const SLOT_PX := 64
const NAME_FONT := 12
const COUNT_FONT := 13
const KEY_FONT := 11

@onready var _margin: MarginContainer = $Margin
@onready var _row: HBoxContainer = $Margin/Row

# Node, not Player, so a test stand-in works too
var _player: Node
var _slots: Array[InventorySlot] = []
var _base_style: StyleBoxFlat
var _highlight: int = 0
# Item id per hand. No entry for empty hand
var _equipped: Dictionary[StringName, StringName] = {}

## First bag slot shown on bar
static func first_slot() -> int:
	return Inventory.capacity() - SIZE

## Find player, build slots, then listen to player and bag. Hidden if no player
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		hide()
		return
	for i in SIZE:
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		slot.index = first_slot() + i
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		slot.add_theme_font_size_override(&"font_size", NAME_FONT)
		slot.get_node(^"Count").add_theme_font_size_override(&"font_size", COUNT_FONT)
		_row.add_child(slot)
		slot.add_child(_key_label(i))
		_slots.append(slot)
	_base_style = _slots[0].get_theme_stylebox(&"normal")
	# Player has no equip yet? Bar only moves its highlight
	if _player.has_signal(&"equipped_changed"):
		_player.equipped_changed.connect(_on_equipped_changed)
	_player.held_item_changed.connect(_on_held_item_changed)
	Inventory.changed.connect(_on_inventory_changed)
	_on_held_item_changed(null)
	_redraw()

## Number key equips its slot. Scroll and D-pad move highlight, equip key toggles it
func _unhandled_input(event: InputEvent) -> void:
	if Dialogue.active or _player.is_holding():
		return
	for i in SIZE:
		if event.is_action_pressed(KEY_ACTIONS[i]):
			_highlight = i
			_toggle(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"hotbar_next"):
		_move_highlight(1)
	elif event.is_action_pressed(&"hotbar_prev"):
		_move_highlight(-1)
	elif event.is_action_pressed(&"equip_toggle"):
		_toggle(_highlight)
	else:
		return
	get_viewport().set_input_as_handled()

## Toggle what slot i holds. Empty? Clear main hand, off-hand stays
func _toggle(i: int) -> void:
	var entry := Inventory.slot(_slots[i].index)
	if entry.is_empty():
		for hand in _equipped.keys():
			if hand != OFF_HAND:
				_player.unequip_item(_equipped[hand])
	elif _player.has_method(&"equip"):
		_player.equip(entry["id"])
	_redraw()

## Step highlight, wrap at either end
func _move_highlight(step: int) -> void:
	_highlight = posmod(_highlight + step, SIZE)
	_redraw()

## Remember what each hand holds, then move highlight to new item
func _on_equipped_changed(hand: StringName, item_id: StringName) -> void:
	if item_id == &"":
		_equipped.erase(hand)
	else:
		_equipped[hand] = item_id
		var marked := _slot_of(item_id)
		if marked != -1:
			_highlight = marked
	_redraw()

## Last copy gone? Unequip it. Then redraw
func _on_inventory_changed() -> void:
	for id in _equipped.values():
		if Inventory.count(id) == 0:
			_player.unequip_item(id)
	_redraw()

## Fade bar while player carries something
func _on_held_item_changed(_item) -> void:
	_margin.modulate.a = CARRYING_ALPHA if _player.is_holding() else 1.0

## Draw each stack, fill equipped slots, then outline highlighted one
func _redraw() -> void:
	var fills := {}
	for hand in _equipped:
		var marked := _slot_of(_equipped[hand])
		if marked != -1:
			fills[marked] = OFF_HAND_FILL if hand == OFF_HAND else EQUIPPED_FILL
	for i in SIZE:
		var slot := _slots[i]
		slot.show_stack(Inventory.slot(slot.index))
		var style := _base_style.duplicate() as StyleBoxFlat
		if fills.has(i):
			style.bg_color = fills[i]
		if i == _highlight:
			style.border_color = HIGHLIGHT_BORDER
			style.set_border_width_all(2)
		slot.add_theme_stylebox_override(&"normal", style)

## Find bar slot holding item_id, highlighted first. -1 if none
func _slot_of(item_id: StringName) -> int:
	if Inventory.slot(_slots[_highlight].index).get("id") == item_id:
		return _highlight
	for i in SIZE:
		if Inventory.slot(_slots[i].index).get("id") == item_id:
			return i
	return -1

## Make key number for top left of slot i
func _key_label(i: int) -> Label:
	var label := Label.new()
	label.text = str(i + 1)
	label.position = Vector2(6, 2)
	label.add_theme_font_size_override(&"font_size", KEY_FONT)
	return label
