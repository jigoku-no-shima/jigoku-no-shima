extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HOTBAR_SCENE := preload("res://ui/hotbar/hotbar.tscn")
const STOCK := preload("res://shop/stocks/island_merchants.tres")
const GENZO_STOCK := preload("res://shop/stocks/genzo.tres")
const RICE := &"rice_ball"
const STEW := &"stew"

var _player: Player
var _hotbar: Hotbar


func before_each() -> void:
	_player = add_child_autofree(PLAYER_SCENE.instantiate())
	_bag({15: [RICE, 3], 16: [STEW, 1], 17: [&"sword", 1]})
	_hotbar = add_child_autofree(HOTBAR_SCENE.instantiate())


func after_all() -> void:
	Inventory.load_state({})


func _bag(layout: Dictionary) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		slots[i] = {"id": String(layout[i][0]), "count": layout[i][1]}
	Inventory.load_state({"slots": slots})


func _key(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	key.pressed = true
	get_viewport().push_input(key)


func _health() -> float:
	return _player.stats.current_health


func _in_hand() -> StringName:
	var item := _player.equipment.get_equipped(&"right_hand")
	return item.id if item != null else &""


func _stand() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 1.0, 10.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child_autofree(ground)
	_player.global_position = Vector3(0.0, 0.05, 0.0)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")


func _attack() -> void:
	var press := InputEventAction.new()
	press.action = &"attack"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	var release := InputEventAction.new()
	release.action = &"attack"
	Input.parse_input_event(release)
	await wait_physics_frames(2)


func test_food_items_are_registered_as_food() -> void:
	var rice := Items.get_item(RICE) as FoodData
	var stew := Items.get_item(STEW) as FoodData
	assert_not_null(rice)
	assert_not_null(stew)
	assert_eq(rice.heal, 30.0)
	assert_eq(stew.heal, 80.0)
	for food in [rice, stew]:
		assert_eq(food.category, ItemData.Category.CONSUMABLE, String(food.id))
		assert_false(food.sellable, String(food.id))
		assert_eq(food.slot, &"right_hand", String(food.id))
		assert_not_null(food.model, String(food.id))


func test_number_key_puts_food_in_hand_without_eating() -> void:
	_player.stats.take_damage(50.0)
	_key(KEY_1)
	assert_eq(_in_hand(), RICE)
	assert_eq(Inventory.count(RICE), 3)
	assert_eq(_health(), 50.0)


func test_number_key_again_takes_food_out() -> void:
	_key(KEY_1)
	_key(KEY_1)
	assert_eq(_in_hand(), &"")


func test_food_replaces_the_weapon_in_hand() -> void:
	_key(KEY_3)
	_key(KEY_1)
	assert_eq(_in_hand(), RICE)
	assert_false(_player.equipment.is_equipped(Items.get_item(&"sword") as EquipmentData))


func test_attack_with_food_in_hand_eats_one_instead_of_swinging() -> void:
	await _stand()
	_player.stats.take_damage(50.0)
	_key(KEY_1)
	var stamina := _player.stats.current_stamina
	await _attack()
	assert_eq(Inventory.count(RICE), 2, "ate one")
	assert_eq(_health(), 80.0)
	assert_ne(_player.state_machine.current_state.name, &"Attack", "no swing")
	assert_eq(_player.stats.current_stamina, stamina, "no stamina spent")


func test_attack_without_food_still_swings() -> void:
	await _stand()
	_key(KEY_3)
	await _attack()
	assert_eq(_player.state_machine.current_state.name, &"Attack")


func test_bites_wait_for_the_cooldown() -> void:
	_player.stats.take_damage(80.0)
	_key(KEY_1)
	_player.eat_held()
	_player.eat_held()
	assert_eq(Inventory.count(RICE), 2, "second bite too soon")
	var ready := Time.get_ticks_msec() + int(_player.EAT_COOLDOWN * 1000.0)
	await wait_until(func() -> bool: return Time.get_ticks_msec() > ready, _player.EAT_COOLDOWN * 3.0)
	_player.eat_held()
	assert_eq(Inventory.count(RICE), 1)


func test_heal_stops_at_max_health() -> void:
	_player.stats.take_damage(20.0)
	assert_true(_player.eat(STEW))
	assert_eq(_health(), _player.stats.get_stat(StatNames.MAX_HEALTH))
	assert_eq(Inventory.count(STEW), 0)


func test_full_health_keeps_food_and_says_so_above_the_bar() -> void:
	_key(KEY_1)
	_player.eat_held()
	assert_eq(Inventory.count(RICE), 3)
	assert_eq(_hotbar.note_text(), "Health and stamina are full")


func test_eating_the_last_one_empties_the_hand() -> void:
	_bag({15: [RICE, 1]})
	_player.stats.take_damage(50.0)
	_key(KEY_1)
	_player.eat_held()
	assert_eq(Inventory.count(RICE), 0)
	assert_eq(_in_hand(), &"")


func test_dead_player_cannot_eat() -> void:
	_player.stats.take_damage(_health())
	assert_false(_player.eat(RICE))
	assert_eq(_health(), 0.0)
	assert_eq(Inventory.count(RICE), 3)


func test_food_put_in_hand_mid_swing_stops_the_combo() -> void:
	var attack: State = _player.state_machine.get_node(^"Attack")
	_key(KEY_1)
	var press := InputEventAction.new()
	press.action = &"attack"
	press.pressed = true
	attack.handle_input(press)
	assert_false(attack._queued)


func test_number_key_still_equips_gear() -> void:
	_key(KEY_3)
	assert_eq(_in_hand(), &"sword")


func test_merchants_sell_food_and_never_buy_it() -> void:
	var sells := {}
	for entry in STOCK.sells:
		sells[entry.item_id] = entry.price
	assert_eq(sells.get(RICE), 8)
	assert_eq(sells.get(STEW), 20)
	for stock: ShopStock in [STOCK, GENZO_STOCK]:
		for row in stock.buy_rows():
			assert_false(row["item"] is FoodData, String(row["item"].id))


func test_new_player_starts_with_an_empty_bag() -> void:
	_player.free()
	Inventory.load_state({})
	add_child_autofree(PLAYER_SCENE.instantiate())
	for i in Inventory.capacity():
		assert_true(Inventory.slot(i).is_empty(), "slot %d" % i)


func test_the_stew_stays_level_however_the_hand_turns() -> void:
	var hand := Node3D.new()
	add_child_autofree(hand)
	var bowl: Node3D = load("res://systems/items/models/stew.tscn").instantiate()
	hand.add_child(bowl)
	for turn: Vector3 in [Vector3(PI, 0.4, 0.3), Vector3(2.2, -1.0, 0.0), Vector3(-1.4, 0.2, 0.9)]:
		hand.rotation = turn
		await wait_process_frames(2)
		assert_almost_eq(bowl.global_basis.y.normalized().dot(Vector3.UP), 1.0, 0.001, str(turn))
