## Bag screen over the game: slot grid plus mission list, read from Inventory
extends CanvasLayer

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "take_half"]
## Mission list pixels per second at full stick tilt
const STICK_SCROLL_SPEED := 600.0
## Carried copy shift off highlighted slot, in slot sizes
const CARRY_OFFSET := Vector2(0.3, -0.3)
const COUNT_COLOR := Color(1, 1, 1, 0.45)

@export var open_sound: AudioStream

@onready var _dim: ColorRect = $Dim
@onready var _center: Control = $Dim/Center
@onready var _body: Control = $Dim/Center/Panel/VBox/Body
@onready var _grid: GridContainer = $Dim/Center/Panel/VBox/Body/Slots/Grid
@onready var _hotbar_row: HBoxContainer = $Dim/Center/Panel/VBox/Body/Slots/Bar/HotbarRow
@onready var _mission_rule: VSeparator = $Dim/Center/Panel/VBox/Body/Rule
@onready var _missions: VBoxContainer = $Dim/Center/Panel/VBox/Body/Missions
@onready var _mission_scroll: ScrollContainer = $Dim/Center/Panel/VBox/Body/Missions/Scroll
@onready var _mission_list: VBoxContainer = $Dim/Center/Panel/VBox/Body/Missions/Scroll/MissionList
@onready var _hint: Label = $Dim/Center/Panel/VBox/Hint

var _player: Player
var _slots: Array[InventorySlot] = []
# Slot the carried stack came from. -1 if nothing is carried
var _carry_from: int = -1
# Copies carried
var _carry_amount: int = 0
# Copy of picked slot riding pointer or highlight
var _carry_preview: Control
var _mouse_mode_before: Input.MouseMode
# Keyboard or controller used last. Pointer hidden, carried copy rides highlight
var _nav: bool = false
# Mouse moved or clicked since bag opened, so pointer marks chosen slot
var _pointed: bool = false
# Right stick tilt on mission list, -1 up to 1 down
var _scroll_tilt: float = 0.0
var _info := ItemInfo.new()
var _info_slot: int = -1
var _hold_on_release: bool = false
var _open_tween: Tween
var _using_pad: bool = false
var _open_audio := AudioStreamPlayer.new()

## Build every slot, fill and number bar row, then listen to bag. Starts hidden
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	for i in Inventory.capacity():
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		slot.index = i
		slot.mouse_pressed.connect(_on_slot_mouse_pressed)
		slot.mouse_released.connect(_on_slot_mouse_released)
		slot.pressed.connect(_press.bind(i, false))
		slot.focus_entered.connect(_move_preview)
		slot.focus_entered.connect(_show_info)
		if i >= Hotbar.first_slot():
			_hotbar_row.add_child(slot)
			slot.theme_type_variation = &"BarSlot"
			slot.show_key(i - Hotbar.first_slot() + 1)
		else:
			_grid.add_child(slot)
		_slots.append(slot)
	_dim.add_child(_info)
	_open_audio.bus = &"SFX"
	_open_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_open_audio)
	Inventory.changed.connect(_redraw)
	Settings.bindings_changed.connect(_show_hint)
	_show_hint()
	visible = false

## Toggle opens or closes, cancel puts carried stack back or closes. Note last input device
func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_hint()
	if event.is_action_pressed("inventory"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if _carry_from != -1:
			_drop_carry()
			_redraw()
			Dialogue.sounds.back()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		# No movement? Not player input, so keep highlight
		if (event as InputEventMouseMotion).screen_relative == Vector2.ZERO:
			return
		_pointed = true
		_set_nav(false)
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus()
		_move_preview()
		_show_info()
	elif event is InputEventMouseButton:
		_set_nav(false)
		# Wheel or release held over from play picks no slot
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_pointed = true
	elif NAV_ACTIONS.any(event.is_action_pressed):
		_set_nav(true)

## Scroll mission list. Nothing highlighted? Highlight slot. Else take half, or place one while carrying. Equip key wears pointed item. Number key sends stack to bar
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var focused := _focused_slot()
	var bar := _bar_slot(event)
	if event is InputEventJoypadMotion and (event.is_action("mission_scroll_up") or event.is_action("mission_scroll_down")):
		_scroll_tilt = event.get_action_strength("mission_scroll_down") - event.get_action_strength("mission_scroll_up")
	elif event.is_action_pressed("mission_scroll_up", true):
		_scroll_page(-1)
	elif event.is_action_pressed("mission_scroll_down", true):
		_scroll_page(1)
	elif focused == -1 and NAV_ACTIONS.any(event.is_action_pressed):
		_slots[0 if _carry_from == -1 else _carry_from].grab_focus()
	elif focused != -1 and event.is_action_pressed("take_half"):
		_press(focused, true)
	elif _equip_pressed(event) and _carry_from == -1 and _equip_target(event) != -1:
		_toggle_equip(_equip_target(event))
	elif bar != -1:
		_send_to_bar(bar)
	else:
		return
	get_viewport().set_input_as_handled()

func _show_hint() -> void:
	_hint.text = "%s or %s to close" % [ControlsMenu.button_name(&"inventory", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]

## Scroll mission list by stick tilt
func _process(delta: float) -> void:
	if visible and _scroll_tilt != 0.0:
		_mission_scroll.get_v_scroll_bar().value += _scroll_tilt * STICK_SCROLL_SPEED * delta

## Freeze the game, free the mouse, then show the bag. Nothing while a dialogue is up
func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_redraw()
	_mission_scroll.scroll_vertical = 0
	_scroll_tilt = 0.0
	_pointed = false
	_mouse_mode_before = Input.get_mouse_mode()
	_set_nav(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true
	_open_tween = MenuFocus.play_open(_open_tween, _dim, _center)
	if open_sound != null:
		_open_audio.stream = open_sound
		_open_audio.play()

## Drop any carried stack, hide the bag, give the mouse back, then unfreeze the game
func close() -> void:
	if not visible:
		return
	_drop_carry()
	get_viewport().gui_release_focus()
	_info.hide()
	_info_slot = -1
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false

## Redraw every slot and the mission list from the bag. Picked slot shows what is left
func _redraw() -> void:
	var marks := _marks()
	for i in _slots.size():
		var entry := Inventory.slot(i)
		var carried := _carry_amount if i == _carry_from else 0
		_slots[i].show_stack(entry, carried)
		var emptied: bool = entry.get("count", 0) - carried <= 0
		_slots[i].mark(&"" if emptied else marks.get(i, &""), false)
	for child in _mission_list.get_children():
		_mission_list.remove_child(child)
		child.queue_free()
	var pocket := Inventory.mission_items()
	var ids := pocket.keys()
	ids.sort()
	for id in ids:
		_add_mission_row(Items.get_item(id).display_name, pocket[id])
	_missions.visible = not ids.is_empty()
	_mission_rule.visible = _missions.visible
	_show_info(true)

func _show_info(force := false) -> void:
	var i := -1 if _carry_from != -1 or not visible else _pointed_slot()
	if i == _info_slot and not force:
		return
	_info_slot = i
	if i == -1 or Inventory.slot(i).is_empty():
		_info.hide()
		return
	var at := _slots[i].get_global_rect()
	at.position.x = _body.global_position.x
	at.end.x = get_viewport().get_visible_rect().end.x
	_info.show_item(Items.get_item(Inventory.slot(i)["id"]), at)

## Add row to mission list: the item's name, then how many in a dimmer weight
func _add_mission_row(item_name: String, count: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	var label := Label.new()
	label.text = item_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := Label.new()
	amount.text = "\u00d7%d" % count
	amount.add_theme_color_override(&"font_color", COUNT_COLOR)
	amount.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(label)
	row.add_child(amount)
	_mission_list.add_child(row)

## Scroll mission list one page. -1 up, 1 down
func _scroll_page(direction: int) -> void:
	var bar := _mission_scroll.get_v_scroll_bar()
	bar.value += direction * bar.page

## Hide pointer and mouse hover for keyboard or controller, bring both back for mouse
func _set_nav(on: bool) -> void:
	if on == _nav:
		return
	_nav = on
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE)
	# Ignoring mouse ends hover on slot under hidden pointer
	for slot in _slots:
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	_show_info()

## Map the one slot showing each equipped item to its hand. Empty if no player
func _marks() -> Dictionary:
	var marks := {}
	if _player == null:
		return marks
	for hand in EquipmentComponent.SLOTS:
		var item := _player.equipment.get_equipped(hand)
		if item == null:
			continue
		var at := _shown_slot(item.id)
		if at != -1:
			marks[at] = hand
	return marks

func _equipped(id: StringName) -> bool:
	for hand in EquipmentComponent.SLOTS:
		var item := _player.equipment.get_equipped(hand)
		if item != null and item.id == id:
			return true
	return false

func _shown_slot(id: StringName) -> int:
	var at := Inventory.equipped_slot(id)
	if at != -1:
		return at
	var bar := get_tree().get_first_node_in_group(Hotbar.GROUP) as Hotbar
	if bar != null:
		at = bar.marked_slot(id)
	if at != -1:
		return at
	for i in Inventory.capacity():
		if Inventory.slot(i).get("id") == id:
			return i
	return -1

## Left picks up the stack, right picks up half, double click gathers more of the item onto it. Carrying? Left places it here, right places one
func _on_slot_mouse_pressed(index: int, button: MouseButton, double: bool) -> void:
	_hold_on_release = button == MOUSE_BUTTON_RIGHT and _carry_from != -1
	if double and button == MOUSE_BUTTON_LEFT and (_carry_from == -1 or _carry_from == index):
		var carrying := _carry_from != -1
		_drop_carry()
		if Inventory.gather(index):
			_pick(index, Inventory.slot(index)["count"])
			return
		_redraw()
		if not carrying:
			_press(index, false)
		return
	if button == MOUSE_BUTTON_RIGHT and _carry_from == -1 and Inventory.slot(index).get("count", 0) == 1 and _wearable(index):
		_toggle_equip(index)
		return
	_press(index, button == MOUSE_BUTTON_RIGHT)

## Equip key, or X on a controller (interact). Taking half a stack is on Y so X is free for this
func _equip_pressed(event: InputEvent) -> bool:
	return event.is_action_pressed("equip_toggle") or (event is InputEventJoypadButton and event.is_action_pressed("interact"))

## Slot an equip press acts on: the highlighted slot for a controller button, else the pointed one
func _equip_target(event: InputEvent) -> int:
	return _focused_slot() if event is InputEventJoypadButton else _pointed_slot()

func _wearable(index: int) -> bool:
	var entry := Inventory.slot(index)
	return _player != null and not entry.is_empty() and Items.get_item(entry["id"]) is EquipmentData

func _toggle_equip(index: int) -> void:
	if not _wearable(index) or _player.is_holding():
		return
	var id: StringName = Inventory.slot(index)["id"]
	var other_copy := _equipped(id) and _shown_slot(id) != index
	Inventory.mark_equipped(index)
	if not other_copy:
		_player.equip(id)
	_redraw()

## Let go over another slot? Place it. Same slot, or right press placed one? Keep carrying. Off the grid? Put it back
func _on_slot_mouse_released(_index: int, _button: MouseButton) -> void:
	var hold := _hold_on_release
	_hold_on_release = false
	if _carry_from == -1 or hold:
		return
	var under := _slot_under_mouse()
	if under != _carry_from:
		_place(under)

## Carrying? Place it here, or one. Else pick up whole stack, or half
func _press(index: int, half: bool) -> void:
	if _carry_from != -1:
		if half:
			_place_one(index)
		else:
			_place(index)
		return
	var held: int = Inventory.slot(index).get("count", 0)
	if held > 0:
		_pick(index, ceili(held / 2.0) if half else held)

## Lift amount copies out of a slot onto the cursor
func _pick(index: int, amount: int) -> void:
	Dialogue.sounds.confirm()
	_carry_from = index
	_carry_amount = amount
	_carry_preview = _slots[index].picked_copy(amount)
	# Under Dim, not layer, so theme reaches it
	_dim.add_child(_carry_preview)
	_move_preview()
	_redraw()

## Move carried copy beside highlighted slot on keyboard or controller, else onto pointer
func _move_preview() -> void:
	if _carry_preview == null:
		return
	var focused := _focused_slot()
	if _nav and focused != -1:
		var slot := _slots[focused]
		_carry_preview.position = slot.global_position + slot.size * CARRY_OFFSET
	else:
		_carry_preview.position = get_viewport().get_mouse_position() - _carry_preview.size / 2

## Put the carried stack into a slot. Own slot, no slot, or refused? Back where it was
func _place(index: int) -> void:
	Dialogue.sounds.confirm()
	var from := _carry_from
	var amount := _carry_amount
	_drop_carry()
	if index != from and index != -1:
		Inventory.move(from, index, amount)
	_redraw()

func _place_one(index: int) -> void:
	if index != _carry_from and not Inventory.move(_carry_from, index, 1):
		return
	Dialogue.sounds.confirm()
	_carry_amount -= 1
	if _carry_amount == 0:
		_drop_carry()
	else:
		InventorySlot.show_copy_count(_carry_preview, _carry_amount)
	_redraw()

## Forget the carried stack then free its preview
func _drop_carry() -> void:
	_carry_from = -1
	_carry_amount = 0
	if _carry_preview != null:
		_carry_preview.queue_free()
		_carry_preview = null

## Move pointed stack into bar slot: swap, pour, or take bar stack out. Carrying or pointing nowhere? Nothing
func _send_to_bar(bar: int) -> void:
	var from := _pointed_slot()
	if _carry_from != -1 or from == -1:
		return
	# Two empties would still swap and send changed
	if Inventory.slot(from).is_empty() and Inventory.slot(bar).is_empty():
		return
	if Inventory.move(from, bar):
		Dialogue.sounds.confirm()

## Highlighted slot. -1 if none
func _focused_slot() -> int:
	var slot := get_viewport().gui_get_focus_owner() as InventorySlot
	return slot.index if slot != null else -1

## Slot under the mouse. -1 if none
func _slot_under_mouse() -> int:
	var pos := get_viewport().get_mouse_position()
	for i in _slots.size():
		if _slots[i].get_global_rect().has_point(pos):
			return i
	return -1

## Highlight on keyboard or controller, else slot under pointer once it moved or clicked. -1 if none
func _pointed_slot() -> int:
	if _nav:
		return _focused_slot()
	return _slot_under_mouse() if _pointed else -1

## Bar slot a number key press names. -1 if none
func _bar_slot(event: InputEvent) -> int:
	for i in Inventory.hotbar_size():
		if event.is_action_pressed(Hotbar.KEY_ACTIONS[i]):
			return Hotbar.first_slot() + i
	return -1
