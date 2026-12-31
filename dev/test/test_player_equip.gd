extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HOTBAR_SCENE := preload("res://ui/hotbar/hotbar.tscn")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const THEME := preload("res://ui/theme.tres")
const SEMI := preload("res://menu/fonts/OpenSans-SemiBold.ttf")
const BOLD := preload("res://menu/fonts/OpenSans-Bold.ttf")
const REGGAE := preload("res://menu/fonts/ReggaeOne-Regular.ttf")
const REGULAR := preload("res://menu/fonts/OpenSans-Regular.ttf")
const CUBE_SCENE := preload("res://systems/items/temp_cube.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const SWORD := &"sword"
const TORCH := &"torch"
const AXE := &"test_axe"
const NOTES := 9

var _player: Player


func before_all() -> void:
	Fixtures.register_items()
	if not Items.exists(AXE):
		var axe := EquipmentData.new()
		axe.id = AXE
		axe.category = ItemData.Category.WEAPON
		axe.max_stack = 1
		axe.slot = &"both_hands"
		Items.register(axe)
	for i in NOTES:
		var id := StringName("test_note_%d" % i)
		if not Items.exists(id):
			var note := Fixtures.make(id, ItemData.Category.MISSION)
			note.display_name = "Note %d" % i
			Items.register(note)


func before_each() -> void:
	_player = add_child_autofree(PLAYER_SCENE.instantiate())
	_bag({15: SWORD, 16: TORCH, 17: AXE})


func after_all() -> void:
	Inventory.load_state({})


func _bag(layout: Dictionary) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		var stack: Array = layout[i] if layout[i] is Array else [layout[i], 1]
		slots[i] = {"id": String(stack[0]), "count": stack[1]}
	Inventory.load_state({"slots": slots})


func _in_hand(hand: StringName) -> StringName:
	var item := _player.equipment.get_equipped(hand)
	return item.id if item != null else &""


func _hotbar() -> Hotbar:
	return add_child_autofree(HOTBAR_SCENE.instantiate())


func _bars(slot: InventorySlot) -> String:
	return "R" if slot._held else ""


func _bar_marks(bar: Hotbar, i: int) -> String:
	return _bars(bar._slots[i])


func _normal(slot: InventorySlot) -> StyleBoxFlat:
	return slot.get_theme_stylebox(&"normal") as StyleBoxFlat


func _open_bag() -> Node:
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	bag.visible = true
	return bag


func _pocket(bag: Node, amount: int) -> void:
	var mission := {}
	for i in amount:
		mission["test_note_%d" % i] = 1
	Inventory.load_state({"mission": mission})
	bag._redraw()


func _free_old_rows() -> void:
	await wait_process_frames(1)


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _tap(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_push(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	_push(release)


func _key(keycode: Key, echo := false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	key.pressed = true
	key.echo = echo
	_push(key)


func _placed_bag() -> Node:
	var bag = _open_bag()
	bag._redraw()
	await wait_process_frames(2)
	return bag


func _pointer_on(slot: Control, moved := true) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = slot.get_global_rect().get_center()
	motion.global_position = motion.position
	motion.screen_relative = Vector2(4, 0) if moved else Vector2.ZERO
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _click(control: Control) -> void:
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	gut_layer.visible = false
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = control.get_global_rect().get_center()
		click.global_position = click.position
		_push(click)
	gut_layer.visible = true


func test_sword_in_hand_and_torch_on_the_hip() -> void:
	_player.equip(SWORD)
	_player.equip(TORCH)
	assert_eq(_in_hand(&"right_hand"), SWORD)
	assert_eq(_in_hand(&"waist_right"), TORCH)


func test_axe_takes_both_hands() -> void:
	_player.equip(SWORD)
	_player.equip(TORCH)
	_player.equip(AXE)
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(_in_hand(&"left_hand"), &"")
	assert_eq(_in_hand(&"both_hands"), AXE)


func test_equip_again_takes_it_off() -> void:
	_player.equip(TORCH)
	_player.equip(TORCH)
	assert_eq(_in_hand(&"waist_right"), &"")


func test_equipped_changed_names_the_hand() -> void:
	watch_signals(_player)
	_player.equip(TORCH)
	assert_signal_emitted_with_parameters(_player, "equipped_changed", [&"waist_right", TORCH])
	_player.equip(TORCH)
	assert_signal_emitted_with_parameters(_player, "equipped_changed", [&"waist_right", &""])


func test_unequip_item_leaves_the_other_hand() -> void:
	_player.equip(SWORD)
	_player.equip(TORCH)
	_player.unequip_item(SWORD)
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(_in_hand(&"waist_right"), TORCH)


func test_picking_up_a_carry_item_empties_the_hands_but_keeps_the_hip_torch() -> void:
	var cube: CarryItem = add_child_autofree(CUBE_SCENE.instantiate())
	_player.equip(SWORD)
	_player.equip(TORCH)
	assert_true(_player.pick_up(cube))
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(_player.equipment.equipped_items(), [Items.get_item(TORCH)])


func test_hands_survive_a_json_round_trip() -> void:
	_player.equip(SWORD)
	_player.equip(TORCH)
	var text := JSON.stringify(_player.save_state())
	assert_eq(JSON.parse_string(text)["equipped"], ["sword", "torch"])
	var bag := Inventory.save_state()
	Inventory.load_state({})
	_player.load_state({})
	assert_true(_player.equipment.equipped_items().is_empty())
	Inventory.load_state(bag)
	_player.load_state(JSON.parse_string(text))
	assert_eq(_in_hand(&"right_hand"), SWORD)
	assert_eq(_in_hand(&"waist_right"), TORCH)


func test_saved_item_missing_from_the_bag_is_skipped() -> void:
	_bag({15: TORCH})
	_player.load_state({"equipped": ["sword", "torch", "ghost"]})
	assert_push_error("saved item sword is not in the bag")
	assert_push_error("saved item ghost is not in the bag")
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(_in_hand(&"waist_right"), TORCH)


func test_bar_marks_main_and_off_hand() -> void:
	var bar := _hotbar()
	bar._toggle(0)
	bar._toggle(1)
	assert_eq(_bar_marks(bar, 0), "R")
	assert_eq(_bar_marks(bar, 1), "")
	assert_true(Inventory.slot(16).is_empty(), "torch went to the belt")


func test_empty_bar_slot_keeps_the_torch() -> void:
	var bar := _hotbar()
	bar._toggle(0)
	bar._toggle(1)
	bar._toggle(4)
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(_in_hand(&"waist_right"), TORCH)
	assert_eq(_bar_marks(bar, 0), "")
	assert_eq(_bar_marks(bar, 1), "")
	assert_true(Inventory.slot(16).is_empty(), "torch went to the belt")


func test_empty_bar_slot_puts_the_axe_away_but_keeps_the_hat() -> void:
	_bag({17: AXE, 18: &"hat"})
	var bar := _hotbar()
	bar._toggle(3)
	bar._toggle(2)
	bar._toggle(4)
	assert_eq(_in_hand(&"both_hands"), &"")
	assert_eq(_in_hand(&"head"), &"hat")


func test_axe_takes_the_mark_from_the_others() -> void:
	var bar := _hotbar()
	bar._toggle(0)
	bar._toggle(1)
	bar._toggle(2)
	assert_eq(_bar_marks(bar, 0), "")
	assert_eq(_bar_marks(bar, 1), "")
	assert_eq(_bar_marks(bar, 2), "R")


func test_last_torch_gone_unequips_only_the_torch() -> void:
	_hotbar()
	_player.equip(SWORD)
	_player.equip(TORCH)
	assert_true(Inventory.remove(TORCH, 1))
	assert_eq(_in_hand(&"waist_right"), &"")
	assert_eq(_in_hand(&"right_hand"), SWORD)


func test_moving_a_weapon_out_of_the_bar_keeps_it_equipped() -> void:
	var bar := _hotbar()
	bar._toggle(0)
	assert_true(Inventory.move(15, 0))
	assert_eq(_in_hand(&"right_hand"), SWORD)
	assert_eq(_bar_marks(bar, 0), "")


func test_bag_marks_hands_and_numbers_the_bar_row() -> void:
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	_player.equip(SWORD)
	_player.equip(TORCH)
	bag._redraw()
	assert_eq(_bars(bag._slots[15]), "R")
	assert_null(bag._slots[16].icon, "torch left the bag")
	assert_eq(bag._worn_slots[3].icon, Items.get_item(TORCH).icon, "and hangs on the belt")
	assert_eq(_bars(bag._slots[17]), "")
	assert_eq(bag._slots[15]._key.text, "1")
	assert_true(bag._slots[19]._key.visible)
	assert_false(bag._slots[0]._key.visible)


func test_bag_marks_one_copy_of_a_doubled_item() -> void:
	_bag({0: SWORD, 1: SWORD})
	_player.equip(SWORD)
	var bag = _open_bag()
	bag._redraw()
	assert_eq(_bars(bag._slots[0]), "R")
	assert_eq(_bars(bag._slots[1]), "", "second sword not held")


func test_bag_marks_the_copy_the_hotbar_marks() -> void:
	_bag({0: SWORD, 15: SWORD, 17: SWORD})
	var bar := _hotbar()
	bar._highlight = 2
	bar._toggle(2)
	var bag = _open_bag()
	bag._redraw()
	assert_eq(_bar_marks(bar, 2), "R", "hotbar marks slot 3")
	assert_eq(_bars(bag._slots[17]), "R", "bag agrees")
	assert_eq(_bars(bag._slots[15]), "")
	assert_eq(_bars(bag._slots[0]), "", "grid copy not held")


func test_moving_the_equipped_sword_keeps_the_mark_on_it() -> void:
	_bag({15: SWORD, 17: SWORD})
	var bar := _hotbar()
	bar._highlight = 0
	bar._toggle(0)
	var bag = _open_bag()
	bag._pick(15, 1)
	bag._place(3)
	bag._pick(17, 1)
	bag._place(15)
	assert_eq(_bars(bag._slots[3]), "R", "mark went with the sword")
	assert_eq(_bars(bag._slots[15]), "", "other sword moved into the old spot")
	assert_eq(_bar_marks(bar, 0), "", "held sword is off the bar")
	assert_eq(_in_hand(&"right_hand"), SWORD)


func test_pressing_another_copy_switches_to_it() -> void:
	_bag({15: SWORD, 17: SWORD})
	var bar := _hotbar()
	bar._highlight = 0
	bar._toggle(0)
	bar._highlight = 2
	bar._toggle(2)
	assert_eq(_in_hand(&"right_hand"), SWORD, "still held")
	assert_eq(_bar_marks(bar, 2), "R")
	assert_eq(_bar_marks(bar, 0), "")
	bar._toggle(2)
	assert_eq(_in_hand(&"right_hand"), &"", "same copy again puts it away")


func test_right_click_on_another_copy_switches_to_it() -> void:
	_bag({0: SWORD, 1: SWORD})
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_RIGHT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(_in_hand(&"right_hand"), SWORD, "still held")
	assert_eq(_bars(bag._slots[1]), "R")
	assert_eq(_bars(bag._slots[0]), "")
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(_in_hand(&"right_hand"), &"", "same copy again takes it off")


func test_bar_slots_use_the_filled_style() -> void:
	var slot := _hotbar()._slots[3]
	var fill := (THEME.get_stylebox(&"normal", &"HudSlot") as StyleBoxFlat).bg_color
	assert_eq(_normal(slot).bg_color, fill)
	assert_gt(fill.a, 0.0)
	assert_eq(slot.get_theme_color(&"highlight_border"), Color.WHITE)


func test_only_the_highlighted_bar_slot_burns() -> void:
	var bar := _hotbar()
	assert_true(bar._slots[0].is_highlighted())
	assert_false(bar._slots[1].is_highlighted())
	bar._move_highlight(1)
	assert_false(bar._slots[0].is_highlighted())
	assert_true(bar._slots[1].is_highlighted())


func test_hat_leaves_the_bar_for_the_head() -> void:
	_bag({15: SWORD, 16: &"hat"})
	var bar := _hotbar()
	bar._toggle(0)
	bar._toggle(1)
	assert_eq(_bar_marks(bar, 0), "R")
	assert_eq(_in_hand(&"head"), &"hat")
	assert_null(bar._slots[1].icon)


func test_carried_stack_takes_its_hand_bar_along() -> void:
	_player.equip(SWORD)
	var bag = _open_bag()
	bag._redraw()
	bag._pick(15, 1)
	assert_eq(_bars(bag._slots[15]), "", "emptied slot drops the bar")
	bag._drop_carry()
	bag._redraw()
	assert_eq(_bars(bag._slots[15]), "R", "put back, bar returns")


func test_carrying_half_leaves_the_bar_on_what_is_left() -> void:
	_bag({0: [&"rice_ball", 4]})
	_player.equip(&"rice_ball")
	var bag = _open_bag()
	bag._redraw()
	bag._pick(0, 2)
	assert_eq(_bars(bag._slots[0]), "R")


func test_bag_fills_only_the_bar_row() -> void:
	var bag = _open_bag()
	assert_eq(bag._slots[15].theme_type_variation, &"BarSlot")
	assert_eq(bag._slots[0].theme_type_variation, &"SlotButton")


func test_mission_items_show_only_when_there_are_some() -> void:
	var bag = _open_bag()
	_pocket(bag, 0)
	assert_false(bag._pocket_title.visible)
	_pocket(bag, 1)
	assert_true(bag._pocket_title.visible)
	assert_eq(bag._pocket_slots.size(), 1)
	await _free_old_rows()


func test_every_mission_item_of_the_game_has_room_and_a_name() -> void:
	var bag = await _placed_bag()
	var mission := {}
	for item in Items.all():
		if item.category == ItemData.Category.MISSION and item.resource_path.contains("/data/"):
			mission[String(item.id)] = 1
	Inventory.load_state({"mission": mission})
	await wait_process_frames(2)
	assert_eq(bag._pocket_slots.size(), mission.size())
	var panel: Rect2 = bag.get_node(^"Dim/Center/Panel").get_global_rect()
	for slot: InventorySlot in bag._pocket_slots:
		assert_true(panel.encloses(slot.get_global_rect()))
	bag._set_nav(true)
	bag._pocket_slots[0].grab_focus()
	assert_eq(_card_name(bag), Items.get_item(bag._pocket_ids[0]).display_name)
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_X)
	assert_eq(bag._carry_from, -1, "mission items stay in the pocket")


func test_controller_a_picks_up_and_places() -> void:
	var bag = _open_bag()
	bag._slots[15].grab_focus()
	_tap(JOY_BUTTON_A)
	assert_eq(bag._carry_from, 15)
	bag._slots[18].grab_focus()
	_tap(JOY_BUTTON_A)
	assert_eq(bag._carry_from, -1)
	assert_eq(Inventory.slot(18).get("id"), SWORD)
	assert_true(Inventory.slot(15).is_empty())


func test_controller_y_takes_half_then_places_one_at_a_time() -> void:
	assert_true(Inventory.add(Fixtures.BAIT, 4))
	var bag = _open_bag()
	bag._slots[0].grab_focus()
	_tap(JOY_BUTTON_Y)
	assert_eq(bag._carry_amount, 2)
	bag._slots[1].grab_focus()
	_tap(JOY_BUTTON_Y)
	assert_eq(bag._carry_amount, 1, "one placed, one still carried")
	assert_eq(Inventory.slot(1).get("count"), 1)
	_tap(JOY_BUTTON_Y)
	assert_eq(bag._carry_from, -1, "last one ends the carry")
	assert_eq(Inventory.slot(0).get("count"), 2)
	assert_eq(Inventory.slot(1).get("count"), 2)


func test_controller_b_puts_back_then_closes() -> void:
	var bag = _open_bag()
	bag._slots[15].grab_focus()
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	assert_eq(bag._carry_from, -1)
	assert_true(bag.visible, "first press keeps bag open")
	assert_eq(Inventory.slot(15).get("id"), SWORD)
	_tap(JOY_BUTTON_B)
	assert_false(bag.visible)


func test_carried_copy_follows_the_highlight() -> void:
	_bag({15: [Fixtures.BAIT, 2]})
	var bag = _open_bag()
	await wait_process_frames(2)
	var first_slot: InventorySlot = bag._slots[15]
	first_slot.grab_focus()
	_tap(JOY_BUTTON_A)
	var first: Vector2 = bag._carry_preview.position
	assert_gt(first.x, first_slot.global_position.x, "right of the slot")
	assert_lt(first.y, first_slot.global_position.y, "above the slot")
	bag._slots[16].grab_focus()
	var step: Vector2 = bag._slots[16].global_position - first_slot.global_position
	assert_almost_eq(bag._carry_preview.position - first, step, Vector2(0.01, 0.01))


func test_still_mouse_keeps_the_highlight() -> void:
	var bag = _open_bag()
	bag._slots[0].grab_focus()
	_push(InputEventMouseMotion.new())
	assert_true(bag._slots[0].has_focus(), "no movement")
	var moved := InputEventMouseMotion.new()
	moved.screen_relative = Vector2(4, 0)
	_push(moved)
	assert_false(bag._slots[0].has_focus(), "real movement")


func test_controller_use_turns_off_mouse_hover() -> void:
	var bag = _open_bag()
	bag._slots[0].grab_focus()
	_tap(JOY_BUTTON_Y)
	assert_eq(bag._slots[9].mouse_filter, Control.MOUSE_FILTER_IGNORE, "controller in use")
	var moved := InputEventMouseMotion.new()
	moved.screen_relative = Vector2(4, 0)
	_push(moved)
	assert_eq(bag._slots[9].mouse_filter, Control.MOUSE_FILTER_STOP, "mouse in use")
	bag._slots[0].grab_focus()
	_tap(JOY_BUTTON_Y)
	bag.close()
	bag.open()
	var reopened: int = bag._slots[9].mouse_filter
	bag.close()
	assert_eq(reopened, Control.MOUSE_FILTER_STOP, "reopened after closing on controller")


func test_number_key_moves_the_pointed_stack_into_the_bar() -> void:
	_bag({0: [Fixtures.BAIT, 4]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("id"), Fixtures.BAIT)
	assert_eq(Inventory.slot(18).get("count"), 4)
	assert_true(Inventory.slot(0).is_empty())


func test_number_key_swaps_a_different_item() -> void:
	_bag({0: [Fixtures.BAIT, 4], 15: SWORD})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_1)
	assert_eq(Inventory.slot(15).get("id"), Fixtures.BAIT)
	assert_eq(Inventory.slot(0).get("id"), SWORD)


func test_number_key_pours_the_same_item_and_leaves_the_rest() -> void:
	_bag({0: [Fixtures.BAIT, 4], 18: [Fixtures.BAIT, 3]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("count"), 5)
	assert_eq(Inventory.slot(0).get("count"), 2)


func test_number_key_swaps_with_a_full_stack_of_the_same_item() -> void:
	_bag({0: [Fixtures.BAIT, 3], 18: [Fixtures.BAIT, 5]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("count"), 3)
	assert_eq(Inventory.slot(0).get("count"), 5)


func test_number_key_on_an_empty_slot_takes_the_bar_item_out() -> void:
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_1)
	assert_eq(Inventory.slot(0).get("id"), SWORD)
	assert_true(Inventory.slot(15).is_empty())


func test_number_key_on_two_empties_or_its_own_slot_changes_nothing() -> void:
	var bag = await _placed_bag()
	watch_signals(Inventory)
	_pointer_on(bag._slots[0])
	assert_eq(bag._pointed_slot(), 0, "pointing at empty slot")
	_key(KEY_4)
	_pointer_on(bag._slots[15])
	assert_eq(bag._pointed_slot(), 15, "pointing at the sword")
	_key(KEY_1)
	assert_signal_not_emitted(Inventory, "changed")
	assert_eq(Inventory.slot(15).get("id"), SWORD)


func test_number_key_swaps_two_bar_slots() -> void:
	var bag = await _placed_bag()
	_pointer_on(bag._slots[15])
	_key(KEY_2)
	assert_eq(Inventory.slot(16).get("id"), SWORD)
	assert_eq(Inventory.slot(15).get("id"), TORCH)


func test_number_key_uses_the_highlight_not_the_hidden_pointer() -> void:
	_bag({0: [Fixtures.BAIT, 4], 1: [Fixtures.FISH, 2]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[1])
	bag._set_nav(true)
	bag._slots[0].grab_focus()
	assert_eq(bag._slot_under_mouse(), 1, "hidden pointer on the fish")
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("id"), Fixtures.BAIT)
	assert_eq(Inventory.slot(1).get("id"), Fixtures.FISH)
	assert_true(bag._slots[0].has_focus(), "highlight stays")


func test_number_keys_wait_for_the_mouse_after_opening() -> void:
	_bag({0: [Fixtures.BAIT, 4]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0], false)
	assert_eq(bag._slot_under_mouse(), 0, "pointer on the bait")
	_key(KEY_4)
	assert_eq(Inventory.slot(0).get("id"), Fixtures.BAIT, "still pointer")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	_push(release)
	_key(KEY_4)
	assert_eq(Inventory.slot(0).get("id"), Fixtures.BAIT, "release held over from play")
	_pointer_on(bag._slots[0])
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("id"), Fixtures.BAIT, "moved pointer")
	bag.close()
	bag.open()
	_key(KEY_4)
	bag.close()
	assert_eq(Inventory.slot(18).get("id"), Fixtures.BAIT, "reopened with still pointer")


func test_a_click_counts_as_pointing() -> void:
	_bag({0: [Fixtures.BAIT, 4]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0], false)
	_click(bag._slots[0])
	assert_eq(bag._carry_from, 0, "first click picks the stack up")
	_click(bag._slots[0])
	assert_eq(bag._carry_from, -1, "second click puts it back")
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("id"), Fixtures.BAIT)


func test_carrying_ignores_the_number_keys() -> void:
	_bag({0: [Fixtures.BAIT, 4]})
	var bag = await _placed_bag()
	bag._slots[0].grab_focus()
	_tap(JOY_BUTTON_A)
	_key(KEY_4)
	assert_eq(bag._carry_from, 0)
	assert_true(Inventory.slot(18).is_empty())


func test_a_held_number_key_moves_once() -> void:
	_bag({0: [Fixtures.BAIT, 4], 15: SWORD})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	_key(KEY_1)
	_key(KEY_1, true)
	assert_eq(Inventory.slot(15).get("id"), Fixtures.BAIT, "echo would swap back")


func test_number_keys_in_the_bag_never_reach_the_hud_bar() -> void:
	var bar := _hotbar()
	var bag = await _placed_bag()
	bag.visible = false
	bag.open()
	_pointer_on(bag._slots[0])
	_key(KEY_3)
	bag.close()
	assert_eq(Inventory.slot(0).get("id"), AXE, "bag took the axe out")
	assert_eq(bar._highlight, 0, "bar never saw the key")
	_key(KEY_3)
	assert_eq(bar._highlight, 2, "bar takes keys once bag closes")


func test_number_key_keeps_a_moved_item_in_hand() -> void:
	var bar := _hotbar()
	_player.equip(SWORD)
	var bag = await _placed_bag()
	bag.visible = false
	bag.open()
	_pointer_on(bag._slots[0])
	_key(KEY_1)
	bag.close()
	assert_eq(Inventory.slot(0).get("id"), SWORD)
	assert_eq(_in_hand(&"right_hand"), SWORD)
	assert_eq(_bars(bag._slots[0]), "R", "bag marks its new slot")
	assert_eq(_bar_marks(bar, 0), "", "bar slot loses the mark")


func _card_name(bag: Node) -> String:
	var lines: PackedStringArray = bag._about.lines()
	return lines[0] if not lines.is_empty() else ""


func test_pointing_at_a_slot_tells_about_it() -> void:
	var bag = await _placed_bag()
	_pointer_on(bag._slots[15])
	assert_eq(_card_name(bag), "Sword")
	_pointer_on(bag._slots[0])
	assert_eq(_card_name(bag), "", "empty slot")


func test_highlight_shows_its_card_on_keys() -> void:
	var bag = await _placed_bag()
	bag._set_nav(true)
	bag._slots[16].grab_focus()
	assert_eq(_card_name(bag), "Torch")


func test_carrying_still_tells_about_the_carried_item() -> void:
	var bag = await _placed_bag()
	_pointer_on(bag._slots[15])
	bag._pick(15, 1)
	_pointer_on(bag._slots[16])
	assert_eq(_card_name(bag), "Sword", "carrying")
	bag._drop_carry()
	bag._redraw()
	assert_eq(_card_name(bag), "Torch", "put back")


func test_number_key_updates_the_card() -> void:
	_bag({0: TORCH})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	assert_eq(_card_name(bag), "Torch")
	_key(KEY_4)
	assert_eq(Inventory.slot(18).get("id"), TORCH, "torch moved")
	assert_eq(_card_name(bag), "", "card goes with the stack")


func test_closing_hides_the_card_and_slots_have_no_tooltip() -> void:
	var bag = await _placed_bag()
	assert_eq(bag._slots[15].tooltip_text, "")
	bag.visible = false
	bag.open()
	_pointer_on(bag._slots[15])
	bag.close()
	assert_eq(_card_name(bag), "")


func test_carried_copy_is_the_faded_item_without_its_box() -> void:
	_bag({0: [&"rice_ball", 3], 15: SWORD})
	var bag = _open_bag()
	bag._redraw()
	for i in [0, 15]:
		var copy: Button = autofree(bag._slots[i].picked_copy(3))
		assert_true(copy.get_theme_stylebox(&"normal") is StyleBoxEmpty, "no box behind slot %d" % i)
		assert_eq(copy.icon, bag._slots[i].icon, "keeps the item")
		assert_eq(copy.get_node(^"Count").text, "3", "keeps the amount")
		assert_lt(copy.modulate.a, 1.0, "faded")


func test_bag_and_hotbar_text_use_the_menu_fonts() -> void:
	var bag = _open_bag()
	_pocket(bag, 1)
	var slot: InventorySlot = bag._slots[0]
	assert_eq(slot.get_theme_font(&"font"), SEMI, "slot name")
	assert_eq(slot._count.get_theme_font(&"font"), BOLD, "count")
	assert_eq(slot._key.get_theme_font(&"font"), REGULAR, "key number")
	var bar_slot := _hotbar()._slots[0]
	assert_eq(bar_slot._count.get_theme_font(&"font"), BOLD, "hotbar count")
	assert_eq(bar_slot._key.get_theme_font(&"font"), REGULAR, "hotbar key number")
	await _free_old_rows()


func test_bag_titles_use_spaced_capitals() -> void:
	var bag = _open_bag()
	var title: Label = bag.get_node(^"Dim/Center/Panel/Title")
	var section: Label = bag.get_node(^"Dim/Center/Panel/PocketTitle")
	for case in [[title, REGGAE, 10, 37], [section, SEMI, 3, 11]]:
		var label: Label = case[0]
		var font := label.get_theme_font(&"font") as FontVariation
		assert_eq(font.base_font, case[1], label.name)
		assert_eq(font.spacing_glyph, case[2], label.name)
		assert_eq(label.get_theme_font_size(&"font_size"), case[3], label.name)
		assert_true(label.uppercase, label.name)
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)


func test_menu_rule_sits_under_the_bag_title() -> void:
	var bag = _open_bag()
	assert_eq(bag.get_node(^"Dim/Center/Panel/TitleRule").scene_file_path, "res://menu/menu_rule.tscn")


func test_every_theme_variation_has_a_base_type() -> void:
	for variation: StringName in [&"BarSlot", &"HeaderLabel", &"HotbarTray", &"SlotButton", &"SlotCount", &"SlotKey", &"SubheaderLabel"]:
		assert_ne(THEME.get_type_variation_base(variation), &"", String(variation))


func test_double_click_equips_nothing() -> void:
	_bag({3: &"hat", 15: SWORD})
	var bag = await _placed_bag()
	for slot: InventorySlot in [bag._slots[15], bag._slots[3]]:
		_pointer_on(slot)
		for double: bool in [false, true]:
			bag._on_slot_mouse_pressed(slot.index, MOUSE_BUTTON_LEFT, double)
			bag._on_slot_mouse_released(slot.index, MOUSE_BUTTON_LEFT)
		assert_eq(bag._carry_from, -1, "picked up, then put back")
	assert_true(_player.equipment.equipped_items().is_empty())


func _real_click(bag: Node, slot: InventorySlot) -> void:
	_pointer_on(slot)
	bag._on_slot_mouse_pressed(slot.index, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_released(slot.index, MOUSE_BUTTON_LEFT)


func test_real_clicks_swap_what_the_cursor_holds() -> void:
	_bag({0: [&"rice_ball", 4], 1: &"gaki_tooth", 15: SWORD})
	var bag = await _placed_bag()
	_real_click(bag, bag._slots[0])
	_real_click(bag, bag._slots[1])
	assert_eq(Inventory.slot(1).get("id"), &"rice_ball", "stays where it was put")
	assert_eq(bag._item_at(bag._carry_from).id, &"gaki_tooth", "the other one rides the cursor")
	_real_click(bag, bag._slots[15])
	assert_eq(Inventory.slot(15).get("id"), &"gaki_tooth")
	assert_eq(bag._item_at(bag._carry_from).id, SWORD)
	_real_click(bag, bag._slots[8])
	assert_eq(bag._carry_from, -1)
	assert_eq(Inventory.slot(8).get("id"), SWORD)


func test_shift_click_with_a_full_cursor_swaps_and_stays() -> void:
	_bag({0: [&"rice_ball", 4], 1: &"gaki_tooth"})
	var bag = await _placed_bag()
	_real_click(bag, bag._slots[0])
	_pointer_on(bag._slots[1])
	bag._on_slot_quick_pressed(1)
	bag._on_slot_mouse_released(1, MOUSE_BUTTON_LEFT)
	assert_eq(Inventory.slot(1).get("id"), &"rice_ball")
	assert_eq(bag._item_at(bag._carry_from).id, &"gaki_tooth")


func test_gear_he_cannot_put_on_goes_back() -> void:
	_bag({0: &"hat"})
	var bag = await _placed_bag()
	var cube: CarryItem = add_child_autofree(CUBE_SCENE.instantiate())
	assert_true(_player.pick_up(cube))
	_real_click(bag, bag._slots[0])
	_real_click(bag, bag._worn_slots[0])
	assert_eq(bag._carry_from, -1)
	assert_eq(Inventory.slot(0).get("id"), &"hat")


func test_a_bar_key_wears_the_copy_on_the_bar() -> void:
	_bag({0: &"hat", 16: &"hat"})
	var bar := _hotbar()
	bar._toggle(1)
	assert_eq(_in_hand(&"head"), &"hat")
	assert_true(Inventory.slot(16).is_empty())
	assert_eq(Inventory.slot(0).get("id"), &"hat")


func test_real_clicks_swap_hats_on_the_hero() -> void:
	_bag({0: &"hat", 1: &"frog_hat"})
	_player.equip(&"hat")
	var bag = await _placed_bag()
	_real_click(bag, bag._slots[1])
	_real_click(bag, bag._worn_slots[0])
	assert_eq(_in_hand(&"head"), &"frog_hat")
	assert_eq(bag._item_at(bag._carry_from).id, &"hat", "old hat on the cursor")
	_real_click(bag, bag._slots[6])
	assert_eq(Inventory.slot(6).get("id"), &"hat")
	assert_eq(_in_hand(&"head"), &"frog_hat")


func test_double_click_gathers_onto_the_carried_stack() -> void:
	_bag({0: [&"rice_ball", 3], 1: [&"rice_ball", 4]})
	_player.equip(&"rice_ball")
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, true)
	assert_eq(bag._carry_from, 0, "still carrying")
	assert_eq(bag._carry_amount, 7, "both stacks gathered")
	assert_eq(bag._carry_preview.icon, Items.get_item(&"rice_ball").icon, "copy keeps the icon")


func test_right_click_puts_a_single_item_on_and_takes_it_off() -> void:
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(15, MOUSE_BUTTON_RIGHT, false)
	assert_eq(_in_hand(&"right_hand"), SWORD, "on")
	assert_eq(bag._carry_from, -1, "not picked up")
	assert_eq(_bars(bag._slots[15]), "R", "bag marks it")
	bag._on_slot_mouse_pressed(15, MOUSE_BUTTON_RIGHT, false)
	assert_eq(_in_hand(&"right_hand"), &"", "off")
	assert_eq(_bars(bag._slots[15]), "")


func test_right_click_still_takes_half_of_a_stack_and_picks_up_a_drop() -> void:
	_bag({0: [&"rice_ball", 4], 1: &"gaki_tooth"})
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_RIGHT, false)
	assert_eq(bag._carry_amount, 2, "half the food")
	assert_eq(_in_hand(&"right_hand"), &"", "food not eaten or held")
	bag._drop_carry()
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(bag._carry_from, 1, "drop picked up")


func test_right_click_while_carrying_places_one() -> void:
	_bag({0: [&"rice_ball", 4]})
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(Inventory.slot(1).get("id"), &"rice_ball")
	assert_eq(Inventory.slot(1).get("count"), 1, "one placed")
	assert_eq(Inventory.slot(0).get("count"), 3)
	assert_eq(bag._carry_from, 0, "rest still carried")
	assert_eq(bag._carry_amount, 3)
	assert_eq(bag._carry_preview.get_node(^"Count").text, "3", "copy shows what is left")
	assert_eq(bag._slots[0]._count.text, "", "origin shows nothing left behind")
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(bag._carry_amount, 1)
	assert_eq(bag._carry_preview.get_node(^"Count").text, "", "single copy shows no number")
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(bag._carry_from, -1, "last one ends the carry")
	assert_eq(Inventory.slot(1).get("count"), 4)
	assert_true(Inventory.slot(0).is_empty())


func test_release_after_placing_one_keeps_carrying() -> void:
	_bag({0: [&"rice_ball", 4]})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_released(0, MOUSE_BUTTON_LEFT)
	assert_eq(bag._carry_amount, 4, "click picks up the stack")
	_pointer_on(bag._slots[1])
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	bag._on_slot_mouse_released(1, MOUSE_BUTTON_RIGHT)
	assert_eq(bag._carry_amount, 3, "release drops nothing more")
	assert_eq(Inventory.slot(1).get("count"), 1)
	assert_eq(Inventory.slot(0).get("count"), 3)


func test_right_drag_of_half_still_places_it_all() -> void:
	_bag({0: [&"rice_ball", 4]})
	var bag = await _placed_bag()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_RIGHT, false)
	_pointer_on(bag._slots[1])
	bag._on_slot_mouse_released(0, MOUSE_BUTTON_RIGHT)
	assert_eq(bag._carry_from, -1)
	assert_eq(Inventory.slot(1).get("count"), 2, "dragged half lands whole")


func test_right_click_on_another_item_or_own_slot() -> void:
	_bag({0: [&"rice_ball", 4], 1: &"gaki_tooth"})
	var bag = _open_bag()
	bag._redraw()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_RIGHT, false)
	assert_eq(Inventory.slot(1).get("id"), &"gaki_tooth", "other item stays")
	assert_eq(bag._carry_amount, 4, "nothing placed")
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_RIGHT, false)
	assert_eq(bag._carry_amount, 3, "one put back")
	assert_eq(Inventory.slot(0).get("count"), 4)
	assert_eq(bag._slots[0]._count.text, "", "origin shows the one put back")


func test_x_puts_on_the_pointed_item_and_never_reaches_the_bar() -> void:
	_bag({0: &"hat", 15: SWORD})
	var bar := _hotbar()
	var bag = await _placed_bag()
	bag.visible = false
	bag.open()
	_pointer_on(bag._slots[0])
	_key(KEY_X)
	var worn := _in_hand(&"head")
	_pointer_on(bag._worn_slots[0])
	_key(KEY_X)
	var after := _in_hand(&"head")
	bag.close()
	assert_eq(worn, &"hat", "X puts it on")
	assert_eq(after, &"", "X again takes it off")
	assert_eq(_in_hand(&"right_hand"), &"", "bar never equipped its sword")
	assert_eq(bar._highlight, 0)


func test_x_equips_the_highlight_on_keys_but_not_while_carrying() -> void:
	var bag = await _placed_bag()
	bag._set_nav(true)
	bag._slots[16].grab_focus()
	_key(KEY_X)
	assert_eq(_in_hand(&"waist_right"), TORCH, "highlighted torch on")
	bag._slots[15].grab_focus()
	_tap(JOY_BUTTON_A)
	_key(KEY_X)
	assert_eq(_in_hand(&"right_hand"), &"", "carrying ignores X")


func test_gamepad_x_equips_the_highlight_but_keyboard_e_does_not() -> void:
	var bag = await _placed_bag()
	bag._set_nav(true)
	bag._slots[16].grab_focus()
	_tap(JOY_BUTTON_X)
	assert_eq(_in_hand(&"waist_right"), TORCH, "X puts it on")
	bag._worn_slots[3].grab_focus()
	_tap(JOY_BUTTON_X)
	assert_eq(_in_hand(&"waist_right"), &"", "X again takes it off")
	_key(KEY_E)
	assert_eq(_in_hand(&"waist_right"), &"", "E is talk, not equip")


const HAT_PLACE := 100
const SHIELD_PLACE := 102
const BELT_PLACE := 103


func _fill_bag(layout: Dictionary) -> void:
	var full := layout.duplicate()
	for i in Inventory.capacity():
		if not full.has(i):
			full[i] = [Fixtures.BAIT, 5]
	_bag(full)


func test_gear_has_a_place_and_weapons_and_food_do_not() -> void:
	var bag = _open_bag()
	assert_eq(bag._worn_slots.size(), Inventory.GEAR_PLACES.size())
	for item in Items.all():
		if item is EquipmentData:
			var weapon: bool = item.category == ItemData.Category.WEAPON or item is FoodData
			assert_eq(bag._place_for(item) == -1, weapon, item.id)


func test_shift_click_wears_and_puts_back() -> void:
	_bag({4: &"hat", 15: SWORD})
	var bag = await _placed_bag()
	bag._on_slot_quick_pressed(4)
	assert_eq(_in_hand(&"head"), &"hat")
	assert_true(Inventory.slot(4).is_empty(), "left the bag")
	assert_eq(bag._worn_slots[0].icon, Items.get_item(&"hat").icon)
	assert_false(bag._shapes[0].visible, "its shape gives way")
	assert_true(bag._shapes[1].visible, "an empty place shows one")
	_pointer_on(bag._worn_slots[0])
	assert_eq(_card_name(bag), Items.get_item(&"hat").display_name, "name shows when pointed at")
	bag._on_slot_quick_pressed(HAT_PLACE)
	assert_eq(_in_hand(&"head"), &"")
	assert_eq(Inventory.slot(0).get("id"), &"hat", "back in the bag")
	assert_eq(Inventory.count(&"hat"), 1)


func test_a_full_bag_keeps_gear_on_but_still_swaps() -> void:
	_bag({0: &"hat"})
	_player.equip(&"hat")
	var gear: Dictionary = Inventory.save_state()["gear"]
	_fill_bag({3: &"frog_hat"})
	var state := Inventory.save_state()
	state["gear"] = gear
	Inventory.load_state(state)
	var bag = await _placed_bag()
	bag._on_slot_quick_pressed(HAT_PLACE)
	assert_eq(_in_hand(&"head"), &"hat", "stays on")
	assert_eq(Inventory.gear(&"head"), &"hat")
	assert_true("No room in the bag" in bag._about.lines(), "says why")
	_player.equip(&"hat")
	assert_eq(_in_hand(&"head"), &"hat", "stays on outside the bag too")
	bag._on_slot_quick_pressed(3)
	assert_eq(_in_hand(&"head"), &"frog_hat", "a swap needs no room")
	assert_eq(Inventory.slot(3).get("id"), &"hat")


func test_mouse_carries_a_hat_to_its_place_and_back() -> void:
	_bag({0: &"hat", 1: &"frog_hat", 15: SWORD})
	var bag = await _placed_bag()
	_pointer_on(bag._slots[0])
	assert_true(bag._worn_slots[0].is_highlighted(), "its place lights up")
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	_pointer_on(bag._worn_slots[0])
	bag._on_slot_mouse_released(0, MOUSE_BUTTON_LEFT)
	assert_eq(_in_hand(&"head"), &"hat", "dragged on")
	assert_true(Inventory.slot(0).is_empty())
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(HAT_PLACE, MOUSE_BUTTON_LEFT, false)
	assert_eq(_in_hand(&"head"), &"frog_hat", "a click on the place swaps")
	assert_eq(bag._item_at(bag._carry_from).id, &"hat", "old hat on the cursor")
	bag._on_slot_mouse_pressed(5, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(HAT_PLACE, MOUSE_BUTTON_LEFT, false)
	assert_null(bag._worn_slots[0].icon, "place empty while carried")
	bag._on_slot_mouse_pressed(7, MOUSE_BUTTON_LEFT, false)
	assert_eq(_in_hand(&"head"), &"", "put into the bag comes off")
	assert_eq(Inventory.slot(7).get("id"), &"frog_hat")
	assert_eq(Inventory.slot(5).get("id"), &"hat")


func test_worn_hat_onto_another_item_picks_that_up() -> void:
	_bag({0: &"hat", 1: SWORD})
	_player.equip(&"hat")
	var bag = await _placed_bag()
	bag._on_slot_mouse_pressed(HAT_PLACE, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_LEFT, false)
	assert_eq(Inventory.slot(1).get("id"), &"hat")
	assert_eq(bag._item_at(bag._carry_from).id, SWORD)
	assert_eq(_in_hand(&"head"), &"")


func test_a_click_on_another_item_swaps_it_onto_the_cursor() -> void:
	_bag({0: [&"rice_ball", 4], 1: &"gaki_tooth", 2: SWORD})
	var bag = await _placed_bag()
	bag._on_slot_mouse_pressed(0, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_LEFT, false)
	assert_eq(Inventory.slot(1), {"id": &"rice_ball", "count": 4})
	assert_eq(bag._item_at(bag._carry_from).id, &"gaki_tooth", "now on the cursor")
	assert_not_null(bag._carry_preview)
	bag._on_slot_mouse_pressed(2, MOUSE_BUTTON_LEFT, false)
	assert_eq(bag._item_at(bag._carry_from).id, SWORD)
	bag._on_slot_mouse_pressed(9, MOUSE_BUTTON_LEFT, false)
	assert_eq(bag._carry_from, -1)
	assert_eq([Inventory.slot(2).get("id"), Inventory.slot(9).get("id")], [&"gaki_tooth", SWORD])
	assert_true(Inventory.slot(0).is_empty())


func test_wrong_place_and_no_place_change_nothing() -> void:
	var bag = await _placed_bag()
	_player.equip(TORCH)
	bag._on_slot_mouse_pressed(15, MOUSE_BUTTON_LEFT, false)
	bag._on_slot_mouse_pressed(HAT_PLACE, MOUSE_BUTTON_LEFT, false)
	assert_eq(_in_hand(&"right_hand"), &"")
	assert_eq(bag._carry_from, -1)
	bag._on_slot_mouse_pressed(BELT_PLACE, MOUSE_BUTTON_LEFT, false)
	assert_eq(bag._carry_from, BELT_PLACE)
	bag._place(-1)
	assert_eq(_in_hand(&"waist_right"), TORCH, "dropped nowhere stays on")
	assert_eq(Inventory.gear(&"waist_right"), TORCH)


func test_dropping_gear_on_the_hero_wears_it() -> void:
	var bag = await _placed_bag()
	bag._on_slot_mouse_pressed(15, MOUSE_BUTTON_LEFT, false)
	var hero := Control.new()
	bag._hero.add_child(hero)
	hero.position = Vector2(200, 300)
	_pointer_on(hero)
	bag._on_slot_mouse_released(15, MOUSE_BUTTON_LEFT)
	assert_eq(_in_hand(&"right_hand"), SWORD)


func test_controller_a_twice_wears_and_takes_off() -> void:
	_bag({3: &"hat"})
	var bag = await _placed_bag()
	bag._set_nav(true)
	bag._slots[3].grab_focus()
	_tap(JOY_BUTTON_A)
	assert_eq(bag._focused_slot(), HAT_PLACE, "highlight jumps to its place")
	_tap(JOY_BUTTON_A)
	assert_eq(_in_hand(&"head"), &"hat")
	_tap(JOY_BUTTON_A)
	assert_eq(bag._focused_slot(), 0, "and to the first free slot")
	_tap(JOY_BUTTON_A)
	assert_eq(_in_hand(&"head"), &"")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	assert_eq(bag._focused_slot(), 0, "B puts it back where it was")
	assert_true(bag.visible)


func test_shield_waits_in_its_place_while_both_hands_are_busy() -> void:
	_bag({15: &"katana", 16: &"shield"})
	var bag = _open_bag()
	_player.equip(&"shield")
	_player.equip(&"katana")
	bag._redraw()
	assert_eq(_in_hand(&"left_hand"), &"")
	assert_eq(bag._item_at(SHIELD_PLACE).id, &"shield", "still his")
	assert_true(bag._worn_slots[2].has_theme_color_override(&"icon_normal_color"), "pale")
	var saved: Dictionary = JSON.parse_string(JSON.stringify([Inventory.save_state(), _player.save_state()]))[0]
	assert_eq(saved["gear"], {"left_hand": "shield"})
	_player.equip(&"katana")
	assert_eq(_in_hand(&"left_hand"), &"shield", "comes back by itself")


func test_shield_survives_carrying_with_a_full_bag() -> void:
	_bag({0: &"shield"})
	_player.equip(&"shield")
	assert_true(Inventory.add(Fixtures.BAIT, 100), "bag full")
	var cube: CarryItem = add_child_autofree(CUBE_SCENE.instantiate())
	assert_true(_player.pick_up(cube))
	assert_eq(_in_hand(&"left_hand"), &"")
	assert_eq(Inventory.count(&"shield"), 1)
	_player.drop_held_item()
	assert_eq(_in_hand(&"left_hand"), &"shield")


func test_worn_gear_survives_a_save() -> void:
	_bag({0: &"hat", 15: &"katana", 16: &"shield"})
	for id: StringName in [&"hat", &"shield", &"katana"]:
		_player.equip(id)
	var saved: Array = JSON.parse_string(JSON.stringify([Inventory.save_state(), _player.save_state()]))
	Inventory.load_state({})
	_player.load_state({})
	Inventory.load_state(saved[0])
	_player.load_state(saved[1])
	assert_eq([_in_hand(&"head"), _in_hand(&"both_hands"), _in_hand(&"left_hand")], [&"hat", &"katana", &""])
	assert_eq(Inventory.gear(&"left_hand"), &"shield")
	assert_eq([Inventory.count(&"hat"), Inventory.count(&"shield"), Inventory.count(&"katana")], [1, 1, 1])


func test_old_save_moves_worn_gear_out_of_a_full_bag_and_loses_nothing() -> void:
	_fill_bag({2: &"hat", 7: &"frog_hat", 9: &"samurai_armor", 15: SWORD, 16: &"shield", 17: TORCH})
	var old := Inventory.save_state()
	old.erase("gear")
	old["equipped"] = {"hat": 2, "sword": 15, "shield": 16}
	var before := {}
	for item in Items.all():
		before[item.id] = Inventory.count(item.id)
	Inventory.load_state(JSON.parse_string(JSON.stringify(old)))
	_player.load_state({"equipped": ["hat", "samurai_armor", "sword", "shield", "torch"]})
	for item in Items.all():
		assert_eq(Inventory.count(item.id), before[item.id], item.id)
	assert_eq([_in_hand(&"head"), _in_hand(&"chest"), _in_hand(&"left_hand"), _in_hand(&"waist_right"), _in_hand(&"right_hand")], [&"hat", &"samurai_armor", &"shield", TORCH, SWORD])
	for i: int in [2, 9, 16, 17]:
		assert_true(Inventory.slot(i).is_empty(), "slot %d freed" % i)
	assert_eq(Inventory.equipped_slot(SWORD), 15)


func test_figure_wears_what_the_player_wears() -> void:
	_bag({0: &"samurai_armor", 15: &"katana", 16: &"shield"})
	var bag = _open_bag()
	for id: StringName in [&"samurai_armor", &"shield", &"katana", &"shield"]:
		_player.equip(id)
		bag._redraw()
		for slot in EquipmentComponent.SLOTS:
			assert_eq(bag._figure.equipment.get_equipped(slot), _player.equipment.get_equipped(slot), "%s after %s" % [slot, id])
	assert_ne(bag._figure.anim_tree.tree_root, _player.anim_tree.tree_root, "own clips")
