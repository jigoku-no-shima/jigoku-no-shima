extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const HOTBAR_SCENE := preload("res://ui/hotbar/hotbar.tscn")
const RICE := &"rice_ball"
const SWORD := &"sword"


func after_each() -> void:
	Inventory.load_state({})


func _bag(layout: Dictionary, worn := {}) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		slots[i] = {"id": String(layout[i][0]), "count": layout[i][1]}
	Inventory.load_state({"slots": slots, "equipped": worn})


func _count(i: int) -> int:
	return Inventory.slot(i).get("count", 0)


func test_goes_to_the_first_free_slot_and_back() -> void:
	_bag({0: [SWORD, 1], 16: [RICE, 4]})
	assert_true(Inventory.quick_move(16))
	assert_eq(Inventory.slot(1), {"id": RICE, "count": 4})
	assert_true(Inventory.quick_move(1))
	assert_eq(Inventory.slot(15), {"id": RICE, "count": 4})


func test_fills_stacks_first_then_a_free_slot() -> void:
	_bag({2: [RICE, 8], 5: [RICE, 10], 7: [RICE, 9], 15: [RICE, 6]})
	assert_true(Inventory.quick_move(15))
	assert_eq([_count(0), _count(2), _count(5), _count(7), _count(15)], [3, 10, 10, 10, 0])


func test_a_full_target_changes_nothing() -> void:
	var layout := {3: [RICE, 5]}
	for i in range(15, 20):
		layout[i] = [SWORD, 1]
	_bag(layout)
	watch_signals(Inventory)
	assert_false(Inventory.quick_move(3))
	assert_eq(_count(3), 5)
	assert_signal_not_emitted(Inventory, "changed")
	assert_false(Inventory.quick_move(4), "empty slot")


func test_a_full_target_takes_what_its_stack_can() -> void:
	var layout := {3: [RICE, 5], 15: [RICE, 8]}
	for i in range(16, 20):
		layout[i] = [SWORD, 1]
	_bag(layout)
	assert_true(Inventory.quick_move(3))
	assert_eq([_count(3), _count(15)], [3, 10])


func test_the_held_mark_follows() -> void:
	_bag({15: [SWORD, 1], 16: [SWORD, 1], 17: [RICE, 2], 1: [RICE, 10], 2: [RICE, 9]}, {"sword": 16, "rice_ball": 17})
	Inventory.quick_move(16)
	assert_eq(Inventory.equipped_slot(SWORD), 0)
	Inventory.quick_move(17)
	assert_eq(Inventory.equipped_slot(RICE), 3)
	Inventory.quick_move(0)
	assert_eq(Inventory.equipped_slot(SWORD), 16)


func test_nothing_is_lost_or_doubled() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids := [RICE, SWORD, &"stew", &"mugwort_tonic"]
	for round_ in 60:
		var layout := {}
		for i in Inventory.capacity():
			if rng.randf() < 0.75:
				var id: StringName = ids[rng.randi() % ids.size()]
				layout[i] = [id, rng.randi_range(1, Items.get_item(id).max_stack)]
		_bag(layout)
		var before := ids.map(Inventory.count)
		for step in 25:
			Inventory.quick_move(rng.randi() % Inventory.capacity())
		assert_eq(ids.map(Inventory.count), before)
		for i in Inventory.capacity():
			if _count(i) > 0:
				assert_lte(_count(i), Items.get_item(Inventory.slot(i)["id"]).max_stack)


func _click(at: Vector2, shift: bool, double := false) -> void:
	for down: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.shift_pressed = shift
		mb.double_click = double and down
		mb.position = at
		mb.global_position = at
		get_viewport().push_input(mb)


func test_shift_click_in_the_bag() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	_bag({15: [SWORD, 1], 16: [RICE, 3]})
	add_child_autofree(HOTBAR_SCENE.instantiate())
	player.equip(SWORD)
	Inventory.mark_equipped(15)
	var bag = add_child_autofree(BAG_SCENE.instantiate())
	bag.visible = true
	bag._redraw()
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	if gut_layer != null:
		gut_layer.hide()
	await wait_process_frames(3)
	_click(bag._slots[15].get_global_rect().get_center(), true)
	assert_eq(Inventory.slot(0).get("id"), SWORD)
	assert_true(player.equipment.is_equipped(Items.get_item(SWORD) as EquipmentData), "still in hand")
	assert_eq(Inventory.equipped_slot(SWORD), 0)
	assert_eq(bag._carry_from, -1, "nothing on the cursor")
	_click(bag._slots[16].get_global_rect().get_center(), true, true)
	assert_eq(Inventory.slot(1), {"id": RICE, "count": 3})
	bag._on_slot_mouse_pressed(1, MOUSE_BUTTON_LEFT, false)
	assert_eq(bag._carry_from, 1, "a plain click still picks up")
	if gut_layer != null:
		gut_layer.show()
