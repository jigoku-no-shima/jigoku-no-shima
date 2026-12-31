extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const BAIT := Fixtures.BAIT
const SWORD := Fixtures.SWORD
const FISH := Fixtures.FISH


func before_all() -> void:
	Fixtures.register_items()


func before_each() -> void:
	Inventory.load_state({})
	watch_signals(Inventory)


func after_all() -> void:
	Inventory.load_state({})


func _layout(slots: Array) -> void:
	Inventory.load_state({"slots": slots})
	watch_signals(Inventory)


func _bait(count: int) -> Dictionary:
	return {"id": String(BAIT), "count": count}


func test_capacity_is_twenty() -> void:
	assert_eq(Inventory.capacity(), 20)


func test_add_fills_a_stack_then_spills() -> void:
	assert_true(Inventory.add(BAIT, 7))
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 2})
	assert_eq(Inventory.count(BAIT), 7)


func test_add_tops_up_before_opening_a_slot() -> void:
	Inventory.add(BAIT, 7)
	Inventory.add(BAIT, 3)
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(2), {})


func test_add_is_all_or_nothing_on_a_full_grid() -> void:
	Inventory.add(BAIT, 10)
	Inventory.add(SWORD, 1)
	assert_true(Inventory.can_add(SWORD, 17))
	assert_false(Inventory.can_add(SWORD, 18))
	assert_false(Inventory.add(SWORD, 18))
	assert_eq(Inventory.count(SWORD), 1)
	assert_true(Inventory.add(SWORD, 17))
	assert_false(Inventory.can_add(BAIT, 1))


func test_has_checks_the_amount() -> void:
	Inventory.add(BAIT, 10)
	assert_true(Inventory.has(BAIT, 10))
	assert_false(Inventory.has(BAIT, 11))
	assert_false(Inventory.has(BAIT, 0))


func test_remove_drains_from_the_highest_slot() -> void:
	Inventory.add(BAIT, 10)
	assert_false(Inventory.remove(BAIT, 11))
	assert_true(Inventory.remove(BAIT, 6))
	assert_eq(Inventory.slot(1), {})
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 4})


func test_remove_takes_grid_before_hotbar_row() -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	slots[3] = _bait(2)
	slots[17] = _bait(2)
	slots[19] = _bait(2)
	_layout(slots)
	assert_true(Inventory.remove(BAIT, 3))
	assert_eq(Inventory.slot(3), {})
	assert_eq(Inventory.slot(17), {"id": BAIT, "count": 2})
	assert_eq(Inventory.slot(19), {"id": BAIT, "count": 1})


func test_move_to_empty_slot_then_swap() -> void:
	_layout([_bait(4), {}, {"id": String(SWORD), "count": 1}])
	assert_true(Inventory.move(0, 1))
	assert_eq(Inventory.slot(0), {})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 4})
	assert_true(Inventory.move(1, 2))
	assert_eq(Inventory.slot(1), {"id": SWORD, "count": 1})
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 4})


func test_move_to_same_slot_does_nothing() -> void:
	assert_false(Inventory.move(5, 5))


func test_move_out_of_range_rejected() -> void:
	assert_false(Inventory.move(0, 20))
	assert_push_error("slot 20 is outside 0..19")


func test_unknown_id_rejected() -> void:
	assert_false(Inventory.add(&"bogus", 1))
	assert_push_error("unknown id bogus")


func test_zero_amount_rejected() -> void:
	assert_false(Inventory.add(FISH, 0))
	assert_push_error("positive amount")


func test_slot_returns_a_copy() -> void:
	Inventory.add(BAIT, 4)
	var copy := Inventory.slot(0)
	copy["count"] = 99
	assert_eq(Inventory.slot(0)["count"], 4)


func test_changed_fires_once_per_change() -> void:
	Inventory.add(BAIT, 4)
	Inventory.add(SWORD, 1)
	Inventory.remove(BAIT, 1)
	Inventory.move(0, 5)
	assert_false(Inventory.add(SWORD, 99))
	assert_signal_emit_count(Inventory, "changed", 4)


func test_save_state_survives_a_json_round_trip() -> void:
	Inventory.add(BAIT, 4)
	Inventory.add(SWORD, 18)
	var state := Inventory.save_state()
	assert_eq(state["slots"].size(), 20)
	assert_eq(state["slots"][0], {"id": "test_bait", "count": 4})
	var back: Dictionary = JSON.parse_string(JSON.stringify(state))
	Inventory.load_state({})
	assert_eq(Inventory.count(SWORD), 0)
	Inventory.load_state(back)
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 4})
	assert_true(Inventory.slot(0)["id"] is StringName)
	assert_true(Inventory.slot(0)["count"] is int)
	assert_eq(Inventory.count(SWORD), 18)


func test_load_skips_an_unknown_item() -> void:
	_layout([{"id": "ghost", "count": 3}, _bait(2)])
	assert_push_error("unknown item ghost in slot 0")
	assert_eq(Inventory.slot(0), {})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 2})


func test_load_truncates_extra_slots() -> void:
	var slots := []
	for i in 22:
		slots.append({})
	slots[2] = _bait(4)
	_layout(slots)
	assert_push_error("22 saved slots, keeping the first 20")
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 4})


func test_move_onto_a_full_stack_of_the_same_item_swaps() -> void:
	_layout([_bait(5), _bait(3)])
	assert_true(Inventory.move(1, 0))
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 3})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 5})


func test_move_onto_the_same_item_merges() -> void:
	_layout([_bait(1), _bait(3)])
	assert_true(Inventory.move(1, 0))
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 4})
	assert_eq(Inventory.slot(1), {})


func test_move_pours_only_what_fits() -> void:
	_layout([{}, _bait(4), _bait(3)])
	assert_true(Inventory.move(1, 2))
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 2})


func test_move_part_of_a_stack_to_an_empty_slot() -> void:
	_layout([{}, {}, _bait(5)])
	assert_true(Inventory.move(2, 0, 2))
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 2})
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 3})


func test_move_part_of_a_stack_onto_the_same_item() -> void:
	_layout([{}, _bait(2), _bait(3)])
	assert_true(Inventory.move(2, 1, 2))
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 4})
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 1})


func test_part_of_a_stack_never_swaps() -> void:
	_layout([_bait(5), _bait(4), {}, {"id": String(SWORD), "count": 1}])
	assert_false(Inventory.move(1, 0, 2))
	assert_false(Inventory.move(1, 3, 2))
	assert_false(Inventory.move(1, 3, 9))
	assert_push_error("slot 1 holds 4, not 9")
	assert_true(Inventory.move(1, 3, 4))
	assert_eq(Inventory.slot(1), {"id": SWORD, "count": 1})
	assert_eq(Inventory.slot(3), {"id": BAIT, "count": 4})


func test_gather_pulls_from_the_lowest_slots_first() -> void:
	_layout([_bait(2), {"id": String(SWORD), "count": 1}, _bait(3), _bait(4)])
	assert_true(Inventory.gather(2))
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(0), {})
	assert_eq(Inventory.slot(3), {"id": BAIT, "count": 4})


func test_gather_with_nothing_to_pull_returns_false() -> void:
	_layout([_bait(5), {"id": String(SWORD), "count": 1}])
	assert_false(Inventory.gather(0))
	assert_false(Inventory.gather(1))
	assert_false(Inventory.gather(10))


func _sword() -> Dictionary:
	return {"id": String(SWORD), "count": 1}


func _slots_with(layout: Dictionary) -> Array:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		slots[i] = layout[i]
	return slots


func test_equipped_copy_follows_a_swap_and_a_move() -> void:
	_layout(_slots_with({0: _sword(), 1: _sword(), 2: _bait(3)}))
	Inventory.mark_equipped(1)
	assert_eq(Inventory.equipped_slot(SWORD), 1)
	Inventory.move(1, 2)
	assert_eq(Inventory.equipped_slot(SWORD), 2, "swapped with the bait")
	Inventory.move(2, 9)
	assert_eq(Inventory.equipped_slot(SWORD), 9, "moved to an empty slot")
	Inventory.move(0, 9)
	assert_eq(Inventory.equipped_slot(SWORD), 0, "other sword swapped in, mark swaps out")


func test_equipped_stack_follows_a_full_pour_and_stays_on_a_split() -> void:
	_layout(_slots_with({0: _bait(2), 1: _bait(2)}))
	Inventory.mark_equipped(0)
	Inventory.move(0, 4, 1)
	assert_eq(Inventory.equipped_slot(BAIT), 0, "split leaves it on what is left")
	Inventory.move(0, 1)
	assert_eq(Inventory.equipped_slot(BAIT), 1, "poured all into the other stack")


func test_equipped_stack_follows_a_gather() -> void:
	_layout(_slots_with({0: _bait(1), 3: _bait(2)}))
	Inventory.mark_equipped(3)
	Inventory.gather(0)
	assert_eq(Inventory.equipped_slot(BAIT), 0)


func test_remove_takes_the_equipped_copy_last() -> void:
	_layout(_slots_with({0: _sword(), 15: _sword()}))
	Inventory.mark_equipped(0)
	Inventory.remove(SWORD, 1)
	assert_eq(Inventory.slot(15), {}, "the other copy went, even from the bar")
	assert_eq(Inventory.equipped_slot(SWORD), 0)
	Inventory.remove(SWORD, 1)
	assert_eq(Inventory.equipped_slot(SWORD), -1, "gone with the last copy")
	Inventory.add(SWORD, 1)
	assert_eq(Inventory.equipped_slot(SWORD), -1, "a new copy is not the old one")


func test_marking_tells_listeners_and_load_forgets() -> void:
	_layout(_slots_with({0: _sword()}))
	var before: int = get_signal_emit_count(Inventory, "changed")
	Inventory.mark_equipped(0)
	assert_eq(get_signal_emit_count(Inventory, "changed"), before + 1)
	Inventory.mark_equipped(0)
	assert_eq(get_signal_emit_count(Inventory, "changed"), before + 1, "same slot again changes nothing")
	_layout(_slots_with({0: _sword()}))
	assert_eq(Inventory.equipped_slot(SWORD), -1)


func test_equipped_slot_is_empty_when_the_slot_holds_something_else() -> void:
	_layout(_slots_with({0: _sword()}))
	Inventory.mark_equipped(0)
	assert_eq(Inventory.equipped_slot(BAIT), -1)
	Inventory.mark_equipped(5)
	assert_eq(Inventory.equipped_slot(SWORD), 0, "empty slot marks nothing")


func test_equipped_copy_survives_a_save() -> void:
	_layout(_slots_with({0: _sword(), 7: _sword()}))
	Inventory.mark_equipped(7)
	var back: Dictionary = JSON.parse_string(JSON.stringify(Inventory.save_state()))
	Inventory.load_state({})
	Inventory.load_state(back)
	assert_eq(Inventory.equipped_slot(SWORD), 7)


func test_load_splits_an_oversized_stack_into_free_slots() -> void:
	Inventory.load_state({"slots": _slots_with({0: _bait(12), 1: _sword()}), "equipped": {String(BAIT): 0, String(SWORD): 1}})
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(1), {"id": SWORD, "count": 1})
	assert_eq(Inventory.slot(2), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(3), {"id": BAIT, "count": 2})
	assert_eq(Inventory.count(BAIT), 12)
	assert_eq(Inventory.equipped_slot(BAIT), 0)
	assert_eq(Inventory.equipped_slot(SWORD), 1)


func test_load_keeps_oversized_excess_in_its_slot_with_no_room() -> void:
	var slots := []
	for i in Inventory.capacity():
		slots.append(_sword())
	slots[0] = _bait(8)
	_layout(slots)
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 8})


func test_load_keeps_a_normal_save_as_saved() -> void:
	var slots := _slots_with({0: _bait(5), 4: _bait(3), 9: _sword()})
	_layout(slots)
	assert_eq(Inventory.save_state()["slots"], slots)


func test_old_save_without_equipped_loads_with_no_mark() -> void:
	Inventory.load_state({"slots": _slots_with({0: _sword()})})
	assert_eq(Inventory.equipped_slot(SWORD), -1)


func test_load_drops_an_equipped_slot_that_does_not_match() -> void:
	Inventory.load_state({"slots": _slots_with({0: _sword(), 1: _bait(2)}), "equipped": {String(SWORD): 1.0, String(BAIT): 99}})
	assert_eq(Inventory.equipped_slot(SWORD), -1)
	assert_eq(Inventory.equipped_slot(BAIT), -1)
	assert_push_error("equipped %s at 1" % SWORD)
	assert_push_error("equipped %s at 99" % BAIT)


func test_an_oversized_stack_in_a_full_bag_survives_two_loads() -> void:
	var slots := []
	for i in Inventory.capacity():
		slots.append(_sword())
	slots[0] = _bait(8)
	_layout(slots)
	Inventory.load_state(Inventory.save_state())
	assert_eq(Inventory.count(BAIT), 8)


func test_a_count_that_is_no_number_skips_only_its_slot() -> void:
	_layout(_slots_with({0: {"id": String(BAIT), "count": null}, 1: _sword()}))
	assert_push_error("bad count for %s" % BAIT)
	assert_eq(Inventory.slot(1), {"id": SWORD, "count": 1})
