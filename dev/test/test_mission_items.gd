extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const KEY := Fixtures.KEY
const SWORD := Fixtures.SWORD
const BAIT := Fixtures.BAIT


func before_all() -> void:
	Fixtures.register_items()


func before_each() -> void:
	Inventory.load_state({})


func after_all() -> void:
	Inventory.load_state({})


func _slots_holding(id: StringName) -> int:
	var n := 0
	for i in Inventory.capacity():
		if Inventory.slot(i).get("id") == id:
			n += 1
	return n


func test_mission_items_go_to_the_pocket() -> void:
	assert_true(Inventory.add(KEY, 3))
	assert_eq(Inventory.count(KEY), 3)
	assert_true(Inventory.has(KEY, 2))
	assert_eq(Inventory.mission_items(), {KEY: 3})
	assert_eq(_slots_holding(KEY), 0)


func test_mission_items_fit_when_the_grid_is_full() -> void:
	Inventory.add(SWORD, 20)
	assert_false(Inventory.can_add(BAIT, 1))
	assert_true(Inventory.can_add(KEY, 1))
	assert_true(Inventory.add(KEY, 2))
	assert_eq(Inventory.count(KEY), 2)
	assert_eq(_slots_holding(KEY), 0)


func test_remove_from_the_pocket() -> void:
	Inventory.add(KEY, 5)
	assert_false(Inventory.remove(KEY, 6))
	assert_true(Inventory.remove(KEY, 2))
	assert_eq(Inventory.mission_items(), {KEY: 3})
	assert_true(Inventory.remove(KEY, 3))
	assert_eq(Inventory.mission_items(), {})
	assert_false(Inventory.remove(KEY, 1))
	assert_false(Inventory.has(KEY))


func test_mission_items_returns_a_copy() -> void:
	Inventory.add(KEY, 4)
	var copy := Inventory.mission_items()
	copy[KEY] = 99
	assert_eq(Inventory.count(KEY), 4)


func test_pocket_survives_a_json_round_trip() -> void:
	Inventory.add(KEY, 4)
	Inventory.add(SWORD, 20)
	var state := Inventory.save_state()
	assert_eq(state["mission"], {"test_key": 4})
	assert_true(state["mission"].keys()[0] is String)
	var back: Dictionary = JSON.parse_string(JSON.stringify(state))
	Inventory.load_state({})
	assert_eq(Inventory.count(KEY), 0)
	Inventory.load_state(back)
	assert_eq(Inventory.mission_items(), {KEY: 4})
	assert_true(Inventory.mission_items()[KEY] is int)
	assert_eq(Inventory.count(SWORD), 20)


func test_save_without_a_mission_key_loads_an_empty_pocket() -> void:
	Inventory.load_state({"slots": [{"id": "test_sword", "count": 1}]})
	assert_eq(Inventory.mission_items(), {})
	assert_eq(Inventory.count(SWORD), 1)


func test_unknown_and_zero_count_entries_are_skipped() -> void:
	Inventory.load_state({"mission": {"ghost": 2, "test_key": 0}})
	assert_push_error("unknown item ghost in the mission pocket")
	assert_push_error("bad count for test_key in the mission pocket")
	assert_eq(Inventory.mission_items(), {})


func test_mission_item_saved_in_a_slot_moves_to_the_pocket() -> void:
	Inventory.load_state({"slots": [{"id": "test_key", "count": 2}]})
	assert_eq(Inventory.slot(0), {})
	assert_eq(Inventory.mission_items(), {KEY: 2})


func test_grid_item_saved_in_the_pocket_moves_to_the_grid() -> void:
	Inventory.load_state({"mission": {"test_bait": 7}})
	assert_eq(Inventory.slot(0), {"id": BAIT, "count": 5})
	assert_eq(Inventory.slot(1), {"id": BAIT, "count": 2})
	assert_eq(Inventory.mission_items(), {})


func test_pocket_overflow_into_a_full_grid_is_dropped() -> void:
	var nineteen := []
	for i in 19:
		nineteen.append({"id": "test_sword", "count": 1})
	Inventory.load_state({"slots": nineteen, "mission": {"test_sword": 3}})
	assert_push_error("no room for 2 test_sword from the mission pocket")
	assert_eq(Inventory.count(SWORD), 20)
	assert_eq(Inventory.slot(19), {"id": SWORD, "count": 1})


func _full_bag() -> Dictionary:
	var missions := Missions.save_state()
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Inventory.add(SWORD, 20)
	return missions


func test_given_items_wait_for_room_and_come_once() -> void:
	var before := _full_bag()
	Missions.set_process(false)
	Missions.start(&"lost_kairi")
	assert_eq(Missions.active(), [&"lost_kairi"] as Array[StringName], "the quest goes on")
	assert_eq(Inventory.count(&"baby_doll"), 1)
	assert_eq(Inventory.count(&"torch") + Inventory.count(&"sword"), 0)
	var saved: Array = JSON.parse_string(JSON.stringify([Missions.save_state(), Inventory.save_state()]))
	assert_eq(saved[0]["owed"], ["torch", "sword"])
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Missions._give_owed()
	assert_eq(Inventory.count(&"torch"), 0, "another game gets nothing")
	Inventory.load_state(saved[1])
	Missions.load_state(saved[0])
	Missions._give_owed()
	assert_eq(Inventory.count(&"torch"), 0, "still no room")
	Inventory.remove(SWORD, 1)
	Missions._give_owed()
	assert_eq([Inventory.count(&"torch"), Inventory.count(&"sword")], [1, 0])
	saved = JSON.parse_string(JSON.stringify([Missions.save_state(), Inventory.save_state()]))
	Inventory.load_state(saved[1])
	Missions.load_state(saved[0])
	Inventory.remove(SWORD, 5)
	for i in 3:
		Missions._give_owed()
	assert_eq([Inventory.count(&"torch"), Inventory.count(&"sword")], [1, 1])
	Inventory.remove(&"torch", 1)
	Missions._give_owed()
	assert_eq(Inventory.count(&"torch"), 0, "never a second one")
	Missions._popups.clear()
	Missions.load_state(before)
	Missions.set_process(true)


func test_a_save_from_before_owes_nothing() -> void:
	var before := Missions.save_state()
	var old := before.duplicate(true)
	old.erase("owed")
	old["active"] = ["lost_kairi"]
	Missions.load_state(old)
	assert_true(&"lost_kairi" in Missions.active())
	assert_eq(Missions._owed, [] as Array[StringName])
	Missions.load_state(before)
