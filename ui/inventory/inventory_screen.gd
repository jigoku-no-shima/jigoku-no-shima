## Bag screen over the game: slot grid plus mission list, read from Inventory
extends CanvasLayer

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]

@onready var _dim: ColorRect = $Dim
@onready var _grid: GridContainer = $Dim/Center/Panel/VBox/Body/Slots/Grid
@onready var _hotbar_row: HBoxContainer = $Dim/Center/Panel/VBox/Body/Slots/Bar/HotbarRow
@onready var _mission_rule: VSeparator = $Dim/Center/Panel/VBox/Body/Rule
@onready var _missions: VBoxContainer = $Dim/Center/Panel/VBox/Body/Missions
@onready var _mission_scroll: ScrollContainer = $Dim/Center/Panel/VBox/Body/Missions/Scroll
@onready var _mission_list: VBoxContainer = $Dim/Center/Panel/VBox/Body/Missions/Scroll/MissionList

var _player: Player
var _slots: Array[InventorySlot] = []
# Slot the carried stack came from. -1 if nothing is carried
var _carry_from: int = -1
# Copies carried
var _carry_amount: int = 0
# Copy of the picked slot riding the cursor
var _carry_preview: Control
var _mouse_mode_before: Input.MouseMode

## Build every slot, fill and number bar row, then listen to bag. Starts hidden
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	for i in Inventory.capacity():
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		slot.index = i
		slot.mouse_pressed.connect(_on_slot_mouse_pressed)
		slot.mouse_released.connect(_on_slot_mouse_released)
		slot.pressed.connect(_on_slot_activated.bind(i))
		var on_bar := i >= Hotbar.first_slot()
		(_hotbar_row if on_bar else _grid).add_child(slot)
		if on_bar:
			slot.theme_type_variation = &"BarSlot"
			slot.show_key(i - Hotbar.first_slot() + 1)
		_slots.append(slot)
	Inventory.changed.connect(_redraw)
	visible = false

## Toggle key opens or closes, cancel closes. Mouse moved? Drop the highlight, carry the stack along
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventMouseMotion:
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus()
		if _carry_preview != null:
			_carry_preview.position = get_viewport().get_mouse_position() - _carry_preview.size / 2

## Keyboard or controller pressed with nothing highlighted? Highlight first slot
func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_viewport().gui_get_focus_owner() != null:
		return
	for action in NAV_ACTIONS:
		if event.is_action_pressed(action):
			_slots[0].grab_focus()
			get_viewport().set_input_as_handled()
			return

## Freeze the game, free the mouse, then show the bag. Nothing while a dialogue is up
func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_redraw()
	_mission_scroll.scroll_vertical = 0
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true

## Drop any carried stack, hide the bag, give the mouse back, then unfreeze the game
func close() -> void:
	if not visible:
		return
	_drop_carry()
	get_viewport().gui_release_focus()
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	# Unpause after this frame's input. Escape is also the quit key the player polls
	get_tree().set_deferred(&"paused", false)

## Redraw every slot and the mission list from the bag. Picked slot shows what is left
func _redraw() -> void:
	var hands := _hands()
	for i in _slots.size():
		var entry := Inventory.slot(i)
		_slots[i].show_stack(entry, _carry_amount if i == _carry_from else 0)
		_slots[i].mark(hands.get(entry.get("id", &""), &""), false)
	for child in _mission_list.get_children():
		_mission_list.remove_child(child)
		child.queue_free()
	var pocket := Inventory.mission_items()
	var ids := pocket.keys()
	ids.sort()
	for id in ids:
		_add_mission_row("%s x%d" % [Items.get_item(id).display_name, pocket[id]])
	_missions.visible = not ids.is_empty()
	_mission_rule.visible = _missions.visible

## Add row to mission list
func _add_mission_row(text: String) -> void:
	var row := Label.new()
	row.text = text
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_list.add_child(row)

## Map each equipped id to its hand. Empty if no player
func _hands() -> Dictionary:
	var hands := {}
	if _player == null:
		return hands
	for hand in EquipmentComponent.SLOTS:
		var item := _player.equipment.get_equipped(hand)
		if item != null:
			hands[item.id] = hand
	return hands

## Left picks up the stack, right picks up half, double click gathers the item first. Carrying? Place it here
func _on_slot_mouse_pressed(index: int, button: MouseButton, double: bool) -> void:
	if double and button == MOUSE_BUTTON_LEFT and (_carry_from == -1 or _carry_from == index):
		_drop_carry()
		Inventory.gather(index)
		var gathered: int = Inventory.slot(index).get("count", 0)
		if gathered > 0:
			_pick(index, gathered)
		return
	if _carry_from != -1:
		_place(index)
		return
	var held: int = Inventory.slot(index).get("count", 0)
	if held > 0:
		_pick(index, ceili(held / 2.0) if button == MOUSE_BUTTON_RIGHT else held)

## Let go over another slot? Place it. Same slot? Keep carrying. Off the grid? Put it back
func _on_slot_mouse_released(_index: int, _button: MouseButton) -> void:
	if _carry_from == -1:
		return
	var under := _slot_under_mouse()
	if under != _carry_from:
		_place(under)

## Accept key picks up the stack or places what is carried
func _on_slot_activated(index: int) -> void:
	if _carry_from != -1:
		_place(index)
		return
	var held: int = Inventory.slot(index).get("count", 0)
	if held > 0:
		_pick(index, held)

## Lift amount copies out of a slot onto the cursor
func _pick(index: int, amount: int) -> void:
	_carry_from = index
	_carry_amount = amount
	_carry_preview = _slots[index].picked_copy(amount)
	# Under Dim, not layer, so theme reaches it
	_dim.add_child(_carry_preview)
	_carry_preview.position = get_viewport().get_mouse_position() - _carry_preview.size / 2
	_redraw()

## Put the carried stack into a slot. Own slot, no slot, or refused? Back where it was
func _place(index: int) -> void:
	var from := _carry_from
	var amount := _carry_amount
	_drop_carry()
	if index != from and index != -1:
		Inventory.move(from, index, amount)
	_redraw()

## Forget the carried stack then free its preview
func _drop_carry() -> void:
	_carry_from = -1
	_carry_amount = 0
	if _carry_preview != null:
		_carry_preview.queue_free()
		_carry_preview = null

## Slot under the mouse. -1 if none
func _slot_under_mouse() -> int:
	var pos := get_viewport().get_mouse_position()
	for i in _slots.size():
		if _slots[i].get_global_rect().has_point(pos):
			return i
	return -1
