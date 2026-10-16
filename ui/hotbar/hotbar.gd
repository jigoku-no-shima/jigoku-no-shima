## Bag's bottom row on screen. Keys equip, scroll and D-pad move highlight
class_name Hotbar
extends CanvasLayer

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
const KEY_ACTIONS: Array[StringName] = [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5"]
const CARRYING_ALPHA := 0.4
const SLOT_PX := 52
const NAME_FONT := 12
const COUNT_FONT := 13

@onready var _tray: PanelContainer = $Tray
@onready var _row: HBoxContainer = $Tray/Row

# Node, not Player, so a test stand-in works too
var _player: Node
var _slots: Array[InventorySlot] = []
var _highlight: int = 0
# Item id per hand. No entry for empty hand
var _equipped: Dictionary[StringName, StringName] = {}

## First bag slot shown on bar
static func first_slot() -> int:
	return Inventory.capacity() - Inventory.hotbar_size()

## Find player, build slots, then listen to player and bag. Hidden if no player
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		hide()
		return
	for i in Inventory.hotbar_size():
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		slot.index = first_slot() + i
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		slot.theme_type_variation = &"BarSlot"
		slot.add_theme_font_size_override(&"font_size", NAME_FONT)
		slot.get_node(^"Count").add_theme_font_size_override(&"font_size", COUNT_FONT)
		_row.add_child(slot)
		slot.show_key(i + 1)
		_slots.append(slot)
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
	for i in Inventory.hotbar_size():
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
			if hand != InventorySlot.OFF_HAND:
				_player.unequip_item(_equipped[hand])
	elif _player.has_method(&"equip"):
		_player.equip(entry["id"])
	_redraw()

## Step highlight, wrap at either end
func _move_highlight(step: int) -> void:
	_highlight = posmod(_highlight + step, Inventory.hotbar_size())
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
	_tray.modulate.a = CARRYING_ALPHA if _player.is_holding() else 1.0

## Draw each stack, mark hands on equipped slots, then outline highlighted one
func _redraw() -> void:
	var hands := {}
	for hand in _equipped:
		var marked := _slot_of(_equipped[hand])
		if marked != -1:
			hands[marked] = hand
	for i in Inventory.hotbar_size():
		var slot := _slots[i]
		slot.show_stack(Inventory.slot(slot.index))
		slot.mark(hands.get(i, &""), i == _highlight)

## Find bar slot holding item_id, highlighted first. -1 if none
func _slot_of(item_id: StringName) -> int:
	if Inventory.slot(_slots[_highlight].index).get("id") == item_id:
		return _highlight
	for i in Inventory.hotbar_size():
		if Inventory.slot(_slots[i].index).get("id") == item_id:
			return i
	return -1
