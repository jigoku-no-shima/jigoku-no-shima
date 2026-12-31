## Inventory over the game: the hero in what he wears, his places, the bag, the hotbar row and mission items
extends CanvasLayer

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "take_half"]
## Carried copy shift off highlighted slot, in slot sizes
const CARRY_OFFSET := Vector2(0.3, -0.3)
const UI := preload("res://ui/theme.tres")
const Figure := preload("res://ui/inventory/hero_figure.gd")
const About := preload("res://ui/inventory/item_about.gd")
const SLOT_SIZE := 60.0
const POCKET_SIZE := 46.0
const PLACE_NAMES: Array[String] = ["Hat", "Armor", "Shield", "Belt", "Legs", "Feet"]
const PLACE_SHAPES: Array[StringName] = [&"samurai_helmet", &"samurai_armor", &"iron_shield", &"torch", &"shin_guards", &"travel_boots"]
const SHAPE := preload("res://ui/inventory/gear_shape.gdshader")
const SHAPE_INSET := 9.0
## Numbers for places that are not in the bag: from here the hero's, then mission items
const WORN := 100
const POCKET := 200
const ON_HERO := 300
## Camera stands this much further back and to the side for big weapons
const BIG_BACK := 1.36
const BIG_SIDE := -0.21
const PAIR_SIDE := 0.05

@export var open_sound: AudioStream
@export var close_sound: AudioStream

@onready var _dim: ColorRect = $Dim
@onready var _center: Control = $Dim/Center
@onready var _hero: TextureRect = $Dim/Center/Panel/Hero
@onready var _view: SubViewport = $Dim/Center/Panel/Hero/View
@onready var _left: VBoxContainer = $Dim/Center/Panel/Left
@onready var _right: VBoxContainer = $Dim/Center/Panel/Right
@onready var _grid: GridContainer = $Dim/Center/Panel/Grid
@onready var _hotbar_row: HBoxContainer = $Dim/Center/Panel/HotbarRow
@onready var _pocket_title: Label = $Dim/Center/Panel/PocketTitle
@onready var _pocket: GridContainer = $Dim/Center/Panel/Pocket
@onready var _about: About = $Dim/Center/Panel/About

var _player: Player
var _slots: Array[InventorySlot] = []
var _worn_slots: Array[InventorySlot] = []
var _shapes: Array[TextureRect] = []
var _pocket_slots: Array[InventorySlot] = []
var _pocket_ids: Array[StringName] = []
var _figure: Figure
var _eye: Vector3
# Place the carried stack came from. -1 if nothing is carried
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
var _info := ItemInfo.new()
var _info_slot: int = -1
var _hold_on_release: bool = false
var _open_tween: Tween
var _open_audio := AudioStreamPlayer.new()

## Build every slot, fill and number bar row, then listen to bag. Starts hidden
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	for i in Inventory.capacity():
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		_listen(slot, i)
		slot.custom_minimum_size = Vector2.ONE * SLOT_SIZE
		if i >= Hotbar.first_slot():
			_hotbar_row.add_child(slot)
			slot.theme_type_variation = &"BarSlot"
			slot.show_key(i - Hotbar.first_slot() + 1)
		else:
			_grid.add_child(slot)
		_slots.append(slot)
	for i in PLACE_NAMES.size():
		var slot: InventorySlot = SLOT_SCENE.instantiate()
		_listen(slot, WORN + i)
		slot.custom_minimum_size = Vector2.ONE * SLOT_SIZE
		(_left if i < 3 else _right).add_child(slot)
		_worn_slots.append(slot)
		_add_shape(slot, Items.get_item(PLACE_SHAPES[i]).icon)
	_dim.add_child(_info)
	_open_audio.bus = &"SFX"
	_open_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_open_audio)
	Inventory.changed.connect(_redraw)
	get_viewport().size_changed.connect(_fit_view)
	if _player != null:
		_place_figure()
	visible = false

func _add_shape(slot: InventorySlot, icon: Texture2D) -> void:
	var shape := TextureRect.new()
	shape.texture = icon
	shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.material = ShaderMaterial.new()
	(shape.material as ShaderMaterial).shader = SHAPE
	slot.add_child(shape)
	shape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(SHAPE_INSET))
	_shapes.append(shape)

func _listen(slot: InventorySlot, index: int) -> void:
	slot.index = index
	slot.mouse_pressed.connect(_on_slot_mouse_pressed)
	slot.mouse_released.connect(_on_slot_mouse_released)
	slot.quick_pressed.connect(_on_slot_quick_pressed)
	slot.pressed.connect(_press.bind(index, false))
	slot.focus_entered.connect(_move_preview)
	slot.focus_entered.connect(_show_info)

## Draws once behind the loading screen, so the first opening does not stutter
func _place_figure() -> void:
	_figure = Figure.make()
	_view.add_child(_figure)
	var camera := _view.get_node(^"Camera") as Camera3D
	camera.make_current()
	_eye = camera.position
	_dress_figure()
	_hero.texture = _view.get_texture()
	_view.process_mode = Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _dress_figure() -> void:
	_figure.dress_like(_player.equipment)
	var weapon := _player.equipment.get_equipped(&"both_hands")
	var big := weapon != null and weapon.attach_point == &"slot"
	var camera := _view.get_node(^"Camera") as Camera3D
	camera.position = _eye * (BIG_BACK if big else 1.0)
	camera.h_offset = 0.0 if not big else PAIR_SIDE if weapon.pair else BIG_SIDE

func _fit_view() -> void:
	if visible:
		_view.size = Vector2i(_hero.size * get_viewport().get_screen_transform().get_scale())

## Toggle opens or closes, cancel puts carried stack back or closes
func _input(event: InputEvent) -> void:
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
			var from := _carry_from
			_drop_carry()
			if _nav:
				_spot(from).grab_focus()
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

## Nothing highlighted? Highlight slot. Else take half, or place one while carrying. Equip key wears pointed item. Number key sends stack to bar
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var focused := _focused_slot()
	var bar := _bar_slot(event)
	if focused == -1 and NAV_ACTIONS.any(event.is_action_pressed):
		_spot(maxi(_carry_from, 0)).grab_focus()
	elif focused != -1 and event.is_action_pressed("take_half"):
		_press(focused, true)
	elif _equip_pressed(event) and _carry_from == -1 and _equip_target(event) != -1:
		_toggle_equip(_equip_target(event))
	elif bar != -1:
		_send_to_bar(bar)
	else:
		return
	get_viewport().set_input_as_handled()

## Freeze the game, free the mouse, then show the bag. Nothing while a dialogue is up
func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_pointed = false
	_mouse_mode_before = Input.get_mouse_mode()
	_set_nav(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true
	_view.process_mode = Node.PROCESS_MODE_INHERIT
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fit_view()
	_redraw()
	_open_tween = MenuFocus.play_open(_open_tween, _dim, _center)
	_play(open_sound)

## Drop any carried stack, hide the bag, give the mouse back, then unfreeze the game
func close() -> void:
	if not visible:
		return
	_drop_carry()
	get_viewport().gui_release_focus()
	_info.hide()
	_about.clear()
	_info_slot = -1
	visible = false
	_view.process_mode = Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false
	_play(close_sound)

func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	Dialogue.sounds.hush()
	_open_audio.stream = sound
	_open_audio.play()

## Redraw every slot from the bag and the hero. Picked slot shows what is left
func _redraw() -> void:
	var marks := _marks()
	for i in _slots.size():
		var entry := Inventory.slot(i)
		var carried := _carry_amount if i == _carry_from else 0
		_slots[i].show_stack(entry, carried)
		var emptied: bool = entry.get("count", 0) - carried <= 0
		_slots[i].mark(&"" if emptied else marks.get(i, &""), _slots[i].is_highlighted())
		_show_wait(_slots[i], &"" if emptied else entry["id"])
	_show_worn()
	_show_pocket()
	if _figure != null and visible:
		_dress_figure()
	_show_info(true)

func _show_wait(slot: InventorySlot, id: StringName) -> void:
	var wait := _player.tonic_wait(id) if _player != null and id != &"" else Vector2.ZERO
	slot.show_wait(wait.x, wait.y)

func _show_worn() -> void:
	for i in _worn_slots.size():
		var item := _worn_item(i)
		var empty := item == null or _carry_from == WORN + i
		_worn_slots[i].show_stack({} if empty else {"id": item.id, "count": 1})
		_shapes[i].visible = empty
		InventorySlot.set_faint(_worn_slots[i], item != null and _player != null and not _player.equipment.is_equipped(item))

func _show_pocket() -> void:
	var items := Inventory.mission_items()
	var ids: Array[StringName] = []
	ids.assign(items.keys())
	ids.sort()
	if ids != _pocket_ids:
		_pocket_ids = ids
		for slot in _pocket_slots:
			_pocket.remove_child(slot)
			slot.queue_free()
		_pocket_slots.clear()
		for i in ids.size():
			var slot: InventorySlot = SLOT_SCENE.instantiate()
			slot.bare = true
			slot.custom_minimum_size = Vector2.ONE * POCKET_SIZE
			_listen(slot, POCKET + i)
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE if _nav else Control.MOUSE_FILTER_STOP
			_pocket.add_child(slot)
			_pocket_slots.append(slot)
	for i in ids.size():
		_pocket_slots[i].show_stack({"id": ids[i], "count": items[ids[i]]})
	_pocket_title.visible = not ids.is_empty()

func _worn_item(place: int) -> EquipmentData:
	var id := Inventory.gear(Inventory.GEAR_PLACES[place])
	return null if id == &"" else Items.get_item(id) as EquipmentData

## Item at a place, null if empty
func _item_at(index: int) -> ItemData:
	if index >= POCKET:
		return Items.get_item(_pocket_ids[index - POCKET])
	if index >= WORN:
		return _worn_item(index - WORN)
	var entry := Inventory.slot(index) if index >= 0 else {}
	return null if entry.is_empty() else Items.get_item(entry["id"])

func _spot(index: int) -> InventorySlot:
	if index >= POCKET:
		return _pocket_slots[index - POCKET]
	return _worn_slots[index - WORN] if index >= WORN else _slots[index]

func _spots() -> Array[InventorySlot]:
	var all := _slots.duplicate()
	all.append_array(_worn_slots)
	all.append_array(_pocket_slots)
	return all

## Hero's place an item belongs to. -1 if it can't be worn
func _place_for(item: ItemData) -> int:
	return WORN + Inventory.GEAR_PLACES.find((item as EquipmentData).slot) if Inventory.is_gear(item) else -1

func _show_info(force := false) -> void:
	var pointed := _pointed_slot() if visible else -1
	var i := _carry_from if _carry_from != -1 else pointed
	if pointed == _info_slot and not force:
		return
	_info_slot = pointed
	var item := _item_at(i)
	var fit := _place_for(item)
	for slot in _spots():
		slot.highlight(slot.index == pointed or slot.index == fit)
	_info.hide()
	_about.clear()
	if item == null:
		if i >= WORN:
			_about.show_empty(PLACE_NAMES[i - WORN], "Empty")
	elif item.picture != null:
		_info.show_item(item, Rect2(_hero.global_position + Vector2(0.0, 112.0), Vector2(get_viewport().get_visible_rect().end.x, 0.0)))
	else:
		_about.show_item(item, _player)

## Hide pointer and mouse hover for keyboard or controller, bring both back for mouse
func _set_nav(on: bool) -> void:
	if on == _nav:
		return
	_nav = on
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE)
	# Ignoring mouse ends hover on slot under hidden pointer
	for slot in _spots():
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	_show_info()

## Map the one slot showing each equipped item to its hand. Empty if no player
func _marks() -> Dictionary:
	var marks := {}
	if _player == null:
		return marks
	for hand in InventorySlot.HANDS:
		var item := _player.equipment.get_equipped(hand)
		if item == null or Inventory.is_worn(item.id):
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
	_hold_on_release = _carry_from != -1
	if index >= WORN and index < POCKET and button == MOUSE_BUTTON_RIGHT and _carry_from in [-1, index]:
		_drop_carry()
		_take_off(index - WORN)
		return
	if double and button == MOUSE_BUTTON_LEFT and index < WORN and not _is_gear(index) and _carry_from in [-1, index]:
		var carrying := _carry_from != -1
		_drop_carry()
		if Inventory.gather(index):
			_pick(index, Inventory.slot(index)["count"])
			return
		_redraw()
		if not carrying:
			_press(index, false)
		return
	if button == MOUSE_BUTTON_RIGHT and _carry_from == -1 and index < WORN and Inventory.slot(index).get("count", 0) == 1 and _wearable(index):
		_toggle_equip(index)
		return
	_press(index, button == MOUSE_BUTTON_RIGHT)

## Shift and click puts gear on the hero or back in the bag, and sends the rest to the hotbar row or back. Carrying? Place it here
func _on_slot_quick_pressed(index: int) -> void:
	_hold_on_release = _carry_from != -1
	if _carry_from != -1:
		_place(index, true)
	elif index >= WORN:
		_press(index, true)
	elif Inventory.is_gear(_item_at(index)):
		_toggle_equip(index)
	elif Inventory.quick_move(index):
		Dialogue.sounds.confirm()

## Equip key, or X on a controller (interact). Taking half a stack is on Y so X is free for this
func _equip_pressed(event: InputEvent) -> bool:
	return event.is_action_pressed("equip_toggle") or (event is InputEventJoypadButton and event.is_action_pressed("interact"))

## Slot an equip press acts on: the highlighted slot for a controller button, else the pointed one
func _equip_target(event: InputEvent) -> int:
	return _focused_slot() if event is InputEventJoypadButton else _pointed_slot()

func _wearable(index: int) -> bool:
	var entry := Inventory.slot(index)
	return _player != null and not entry.is_empty() and Items.get_item(entry["id"]) is EquipmentData

func _is_gear(index: int) -> bool:
	return index < WORN and _wearable(index) and not _item_at(index) is FoodData

func _wear(index: int) -> void:
	if not _equipped(Inventory.slot(index)["id"]):
		_toggle_equip(index)
	elif not _player.is_holding():
		Inventory.mark_equipped(index)

func _take_off(place: int, to: int = -1) -> void:
	var item := _worn_item(place)
	if item == null or _player == null or _player.is_holding():
		_redraw()
		return
	if Inventory.take_off(item.slot, to):
		_player.unequip_item(item.id)
		Dialogue.sounds.confirm()
		_redraw()
	else:
		_redraw()
		Dialogue.sounds.back()
		_about.show_empty(item.display_name, "No room in the bag")

func _toggle_equip(index: int) -> void:
	if index >= WORN:
		if index < POCKET:
			_take_off(index - WORN)
		return
	if not _wearable(index) or _player.is_holding():
		_redraw()
		return
	var id: StringName = Inventory.slot(index)["id"]
	if Inventory.is_gear(_item_at(index)):
		if not Inventory.is_worn(id) and Inventory.wear(id, index):
			_player.equip(id)
		_redraw()
		return
	var other_copy := _equipped(id) and _shown_slot(id) != index
	Inventory.mark_equipped(index)
	if not other_copy:
		_player.equip(id)
	_redraw()

## Let go over another slot? Place it. Same slot, or the press placed something? Keep carrying. Off the grid? Put it back
func _on_slot_mouse_released(_index: int, _button: MouseButton) -> void:
	var hold := _hold_on_release
	_hold_on_release = false
	if _carry_from == -1 or hold:
		return
	var under := _slot_under_mouse()
	if under == -1 and _hero.get_global_rect().has_point(get_viewport().get_mouse_position()):
		under = ON_HERO
	if under != _carry_from:
		_place(under)

## Carrying? Place it here, or one. Else pick up whole stack, or half. On keys gear jumps to its place on the hero, and back
func _press(index: int, half: bool) -> void:
	if _carry_from != -1:
		if half and index < WORN and _carry_from < WORN:
			_place_one(index)
		else:
			_place(index, true)
		return
	if index >= WORN:
		if index >= POCKET or _worn_item(index - WORN) == null:
			return
		if half:
			_toggle_equip(index)
			return
		_pick(index, 1)
		if _nav:
			for slot in _slots:
				if Inventory.slot(slot.index).is_empty():
					slot.grab_focus()
					break
		return
	var held: int = Inventory.slot(index).get("count", 0)
	if held > 0:
		_pick(index, ceili(held / 2.0) if half else held)
		var place := _place_for(_item_at(index))
		if _nav and place != -1:
			_spot(place).grab_focus()

## Lift amount copies out of a slot onto the cursor
func _pick(index: int, amount: int) -> void:
	Dialogue.sounds.confirm()
	_carry_from = index
	_carry_amount = amount
	_carry_preview = _spot(index).picked_copy(amount)
	_carry_preview.theme = UI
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
		var slot := _spot(focused)
		_carry_preview.position = slot.global_position + slot.size * CARRY_OFFSET
	else:
		_carry_preview.position = get_viewport().get_mouse_position() - _carry_preview.size / 2

## Put the carried stack into a slot or on the hero. Own slot, no slot, or refused? Back where it was. pick_up takes what lay there onto the cursor
func _place(index: int, pick_up := false) -> void:
	var from := _carry_from
	var amount := _carry_amount
	_drop_carry()
	if from >= WORN:
		if index >= 0 and index < WORN:
			_place_worn(from - WORN, index, pick_up)
			return
		Dialogue.sounds.back()
	elif index >= WORN:
		if index == _place_for(_item_at(from)) or index == ON_HERO and _is_gear(from):
			var before := _item_at(from)
			_wear(from)
			pick_up = pick_up and _item_at(from) != before
		else:
			Dialogue.sounds.back()
			pick_up = false
	else:
		Dialogue.sounds.confirm()
		pick_up = pick_up and index != from and amount == Inventory.slot(from)["count"]
		if index != from and index != -1:
			Inventory.move(from, index, amount)
	var left: int = Inventory.slot(from).get("count", 0) if from < WORN else 0
	if pick_up and left > 0:
		_pick(from, left)
	else:
		_redraw()

func _place_worn(place: int, index: int, pick_up: bool) -> void:
	var there := _item_at(index)
	if there == null:
		_take_off(place, index)
	elif _place_for(there) == WORN + place:
		_toggle_equip(index)
	else:
		var free := -1
		for i in _slots.size():
			if free == -1 and Inventory.slot(i).is_empty():
				free = i
		_take_off(place, free)
		if _worn_item(place) == null and Inventory.move(free, index) and pick_up:
			_pick(free, Inventory.slot(free)["count"])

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
	if _carry_from != -1 or from == -1 or from >= WORN:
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
	for i in _worn_slots.size():
		if _worn_slots[i].get_global_rect().has_point(pos):
			return WORN + i
	for i in _pocket_slots.size():
		if _pocket_slots[i].get_global_rect().has_point(pos):
			return POCKET + i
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
