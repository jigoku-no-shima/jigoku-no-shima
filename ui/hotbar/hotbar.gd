## Bag's bottom row on screen. Keys equip, scroll and D-pad move highlight
class_name Hotbar
extends CanvasLayer

const GROUP := &"hotbar"
const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
const KEY_ACTIONS: Array[StringName] = [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5"]
const CARRYING_ALPHA := 0.4
const SLOT_PX := 52
const NAME_FONT := 12
const COUNT_FONT := 13
const NOTE_FONT := 18
const NOTE_HOLD := 1.5
const NOTE_FADE := 0.5
## Highlighted slot swells this much then settles, so a switch is easy to catch
const POP_SCALE := 1.1
const POP_TIME := 0.22

@onready var _tray: PanelContainer = $Tray
@onready var _row: HBoxContainer = $Tray/Row
@onready var _slot_sound: AudioStreamPlayer = $SlotSound

# Node, not Player, so a test stand-in works too
var _player: Node
var _slots: Array[InventorySlot] = []
var _highlight: int = 0
# Item id per hand. No entry for empty hand
var _equipped: Dictionary[StringName, StringName] = {}
var _note := Label.new()
var _note_tween: Tween
# Slot the highlight last popped on. -1 before the first draw, which doesn't pop
var _popped: int = -1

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
		slot.theme_type_variation = &"HudSlot"
		slot.add_theme_font_size_override(&"font_size", NAME_FONT)
		slot.get_node(^"Count").add_theme_font_size_override(&"font_size", COUNT_FONT)
		slot.offset_transform_enabled = true
		slot.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		_row.add_child(slot)
		slot.show_key(i + 1)
		_slots.append(slot)
	add_to_group(GROUP)
	_add_note()
	# Player has no equip yet? Bar only moves its highlight
	if _player.has_signal(&"equipped_changed"):
		_player.equipped_changed.connect(_on_equipped_changed)
	if _player.has_signal(&"eat_refused"):
		_player.eat_refused.connect(say)
	if _player.has_signal(&"tonic_waits"):
		_player.tonic_waits.connect(_cover_tonics)
		_player.tonic_refused.connect(_on_tonic_refused)
	_player.held_item_changed.connect(_on_held_item_changed)
	Inventory.changed.connect(_on_inventory_changed)
	_on_held_item_changed(null)
	_redraw()

func say(text: String) -> void:
	_note.text = text
	_note.modulate.a = 1.0
	if _note_tween != null:
		_note_tween.kill()
	_note_tween = create_tween()
	_note_tween.tween_interval(NOTE_HOLD)
	_note_tween.tween_property(_note, "modulate:a", 0.0, NOTE_FADE)

func _cover_tonics() -> void:
	if not is_instance_valid(_player) or not _player.has_method(&"tonic_wait"):
		return
	for slot in _slots:
		var entry := Inventory.slot(slot.index)
		var wait: Vector2 = Vector2.ZERO if entry.is_empty() else _player.tonic_wait(entry["id"])
		slot.show_wait(wait.x, wait.y)

func _on_tonic_refused() -> void:
	var at := _slot_of(_equipped.get(&"right_hand", &""))
	for slot in _slots:
		if at != -1 and slot != _slots[at]:
			continue
		var shake := slot.create_tween()
		for side: float in [-5.0, 5.0, -3.0, 0.0]:
			shake.tween_property(slot, ^"offset_transform_position", Vector2(side, 0.0), 0.04)

func note_text() -> String:
	return _note.text if _note.modulate.a > 0.0 else ""

## Number key equips its slot. Scroll and D-pad move highlight, equip key toggles it
func _unhandled_input(event: InputEvent) -> void:
	if _player == null or Dialogue.active or _player.is_talking or _player.is_holding():
		return
	for i in Inventory.hotbar_size():
		if event.is_action_pressed(KEY_ACTIONS[i]):
			if i != _highlight:
				_slot_sound.play()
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

## Toggle what slot i holds, or switch to it if another copy is held. Empty? Clear main hand, off-hand stays
func _toggle(i: int) -> void:
	var entry := Inventory.slot(_slots[i].index)
	if entry.is_empty():
		for hand in _equipped.keys():
			if hand in [&"right_hand", &"both_hands"]:
				_player.unequip_item(_equipped[hand])
	elif _player.has_method(&"equip") and Items.get_item(entry["id"]) is EquipmentData:
		var other_copy: bool = entry["id"] in _equipped.values() and _slot_of(entry["id"]) != i
		Inventory.mark_equipped(_slots[i].index)
		if not other_copy:
			_player.equip(entry["id"])
	_redraw()

## Step highlight, wrap at either end
func _move_highlight(step: int) -> void:
	_slot_sound.play()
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
	_cover_tonics()
	_redraw()

func _add_note() -> void:
	_note.name = "Note"
	_note.theme = _tray.theme
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_theme_font_size_override(&"font_size", NOTE_FONT)
	_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_note.add_theme_constant_override(&"outline_size", 6)
	_note.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_note.offset_top = _tray.offset_top - 8
	_note.offset_bottom = _tray.offset_top - 8
	_note.modulate.a = 0.0
	add_child(_note)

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
	if _highlight != _popped:
		if _popped != -1:
			_pop(_slots[_highlight])
		_popped = _highlight

func _pop(slot: Control) -> void:
	slot.offset_transform_scale = Vector2.ONE * POP_SCALE
	slot.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(slot, ^"offset_transform_scale", Vector2.ONE, POP_TIME)

func marked_slot(item_id: StringName) -> int:
	var i := _slot_of(item_id)
	return -1 if i == -1 else _slots[i].index

## Find bar slot holding the equipped copy of item_id, else highlighted first. -1 if none or equipped copy is off the bar
func _slot_of(item_id: StringName) -> int:
	if Inventory.is_worn(item_id):
		return -1
	var worn := Inventory.equipped_slot(item_id)
	if worn != -1:
		return worn - first_slot() if worn >= first_slot() else -1
	if Inventory.slot(_slots[_highlight].index).get("id") == item_id:
		return _highlight
	for i in Inventory.hotbar_size():
		if Inventory.slot(_slots[i].index).get("id") == item_id:
			return i
	return -1
