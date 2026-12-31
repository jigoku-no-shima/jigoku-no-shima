extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HOTBAR_SCENE := preload("res://ui/hotbar/hotbar.tscn")
const STOCK := preload("res://shop/stocks/island_merchants.tres")
const MUGWORT := &"mugwort_tonic"
const GINGER := &"ginger_tonic"
const VIPER := &"viper_tonic"

var _player: Player
var _hotbar: Hotbar


func before_each() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	add_child_autofree(_player)
	_bag({15: [MUGWORT, 3], 16: [GINGER, 3], 17: [VIPER, 1], 18: [&"rice_ball", 3], 19: [&"sword", 1]})
	_hotbar = add_child_autofree(HOTBAR_SCENE.instantiate())
	await wait_until(_player.is_on_floor, 2.0)


func after_each() -> void:
	Inventory.load_state({})


func _bag(layout: Dictionary) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		slots[i] = {"id": String(layout[i][0]), "count": layout[i][1]}
	Inventory.load_state({"slots": slots})


func _state() -> StringName:
	return _player.state_machine.current_state.name


func _drink(id: StringName) -> void:
	if not _player.equipment.is_equipped(Items.get_item(id) as EquipmentData):
		_player.equip(id)
	_player.eat_held()


func _finish() -> void:
	await wait_until(func() -> bool: return _state() != &"Drink", 3.0)


func test_mugwort_heals_a_share_over_time() -> void:
	_player.stats.take_damage(80.0)
	_drink(MUGWORT)
	assert_eq(_state(), &"Drink")
	assert_eq(Inventory.count(MUGWORT), 3, "nothing used before the swallow")
	await _finish()
	assert_eq(Inventory.count(MUGWORT), 2)
	assert_lt(_player.stats.current_health, 35.0, "not at once")
	await wait_seconds(6.5)
	assert_almost_eq(_player.stats.current_health, 80.0, 0.5)


func test_ginger_fills_stamina() -> void:
	_player.stats.set_current(50.0, 5.0)
	_drink(GINGER)
	await _finish()
	assert_eq(_player.stats.current_stamina, _player.stats.get_stat(StatNames.MAX_STAMINA))
	assert_eq(_player.stats.current_health, 50.0)
	_player.stats.try_spend_stamina(50.0)
	await wait_seconds(0.5)
	assert_gt(_player.stats.current_stamina, 53.0, "comes back without the usual pause")


func test_viper_raises_attack_then_wears_off() -> void:
	var before := _player.stats.get_stat(StatNames.ATTACK_POWER)
	_drink(VIPER)
	await _finish()
	assert_eq(_player.equipment.get_equipped(&"right_hand"), null, "last one leaves the hand")
	assert_almost_eq(_player.stats.get_stat(StatNames.ATTACK_POWER), before * 1.25, 0.01)
	var drink: DrinkState = _player.state_machine.get_node(^"Drink")
	drink._running[Items.get_item(VIPER) as TonicData] = 0.05
	await wait_seconds(0.2)
	assert_almost_eq(_player.stats.get_stat(StatNames.ATTACK_POWER), before, 0.01)


func test_a_second_tonic_has_to_wait() -> void:
	_player.stats.take_damage(80.0)
	_drink(MUGWORT)
	await _finish()
	_drink(GINGER)
	assert_ne(_state(), &"Drink")
	assert_eq(Inventory.count(GINGER), 3)
	assert_eq(_hotbar.note_text(), "")
	assert_true(is_instance_valid(_hotbar._slots[0]._shade), "the slot shows the wait")
	assert_true(is_instance_valid(_hotbar._slots[1]._shade))
	assert_null(_hotbar._slots[3]._shade, "rice does not wait")
	await wait_seconds(2.1)
	assert_false(is_instance_valid(_hotbar._slots[1]._shade))
	_drink(GINGER)
	assert_eq(_state(), &"Drink", "two seconds are enough")
	await _finish()
	assert_eq(_player.state_machine.get_node(^"Drink")._running.size(), 2, "both work side by side")


func test_the_same_tonic_waits_until_it_wore_off() -> void:
	_player.stats.set_current(1.0, 100.0)
	_drink(MUGWORT)
	await _finish()
	await wait_seconds(2.5)
	_drink(MUGWORT)
	assert_ne(_state(), &"Drink")
	assert_eq(Inventory.count(MUGWORT), 2, "a refused one is not used up")
	assert_true(is_instance_valid(_hotbar._slots[0]._shade), "its slot stays covered while it works")
	assert_false(is_instance_valid(_hotbar._slots[1]._shade), "the others are free")
	await wait_seconds(4.0)
	assert_false(is_instance_valid(_hotbar._slots[0]._shade))
	_drink(MUGWORT)
	assert_eq(_state(), &"Drink")


func test_the_cover_follows_a_moved_stack_and_goes_on_death() -> void:
	_drink(GINGER)
	await _finish()
	await wait_seconds(2.2)
	Inventory.move(16, 15)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(_hotbar._slots[0]._shade))
	assert_false(is_instance_valid(_hotbar._slots[1]._shade))
	_player.stats.take_damage(999.0)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(_hotbar._slots[0]._shade), "nothing works after death")


func test_a_hit_while_drinking_spills_nothing_and_heals_nothing() -> void:
	_player.stats.take_damage(50.0)
	_drink(MUGWORT)
	await wait_physics_frames(10)
	_player.state_machine.change_state(&"Hurt")
	await wait_seconds(1.0)
	assert_eq(Inventory.count(MUGWORT), 3)
	assert_eq(_player.stats.current_health, 50.0)
	_drink(MUGWORT)
	assert_eq(_state(), &"Drink", "free to try again")


func test_full_health_keeps_the_mugwort() -> void:
	_drink(MUGWORT)
	assert_ne(_state(), &"Drink")
	assert_eq(Inventory.count(MUGWORT), 3)
	assert_eq(_hotbar.note_text(), "")


func test_switching_away_mid_drink_uses_nothing() -> void:
	_player.stats.take_damage(50.0)
	_drink(MUGWORT)
	await wait_physics_frames(5)
	_player.equip(&"sword")
	await _finish()
	assert_eq(Inventory.count(MUGWORT), 3)
	assert_eq(_player.stats.current_health, 50.0)


func test_death_ends_the_effect() -> void:
	var before := _player.stats.get_stat(StatNames.ATTACK_POWER)
	_drink(VIPER)
	await _finish()
	_player.stats.take_damage(999.0)
	assert_almost_eq(_player.stats.get_stat(StatNames.ATTACK_POWER), before, 0.01)
	await wait_seconds(0.3)
	assert_eq(_player.stats.current_health, 0.0)


func test_a_save_keeps_the_tonics_and_no_boost() -> void:
	_player.equip(VIPER)
	var bag: Dictionary = JSON.parse_string(JSON.stringify(Inventory.save_state()))
	var hero: Dictionary = JSON.parse_string(JSON.stringify(_player.save_state()))
	_player.equipment.unequip_all()
	Inventory.load_state(bag)
	_player.load_state(hero)
	assert_eq(Inventory.slot(15), {"id": MUGWORT, "count": 3})
	assert_eq(_player.equipment.get_equipped(&"right_hand").id, VIPER)
	assert_true(_player.holds_food())


func test_rice_restores_stamina_even_at_full_health() -> void:
	_player.stats.set_current(100.0, 20.0)
	_player.stats._regen_wait = 5.0
	assert_true(_player.eat(&"rice_ball"))
	assert_eq(_player.stats.current_stamina, 50.0)


func test_yohei_sells_them_after_their_missions() -> void:
	var sells := {}
	for entry in STOCK.sells:
		sells[entry.item_id] = [entry.price, entry.unlocked_by_mission]
	assert_eq(sells[MUGWORT], [40, &"lost_kairi"])
	assert_eq(sells[GINGER], [30, &"splinter"])
	assert_eq(sells[VIPER], [60, &"splinter"])


func test_card_says_what_it_does() -> void:
	var card: ItemInfo = add_child_autofree(ItemInfo.new())
	card.show_item(Items.get_item(MUGWORT), Rect2(100, 100, 64, 64))
	assert_eq(card.lines().slice(0, 3), PackedStringArray(["Mugwort Tonic", "Tonic", "60% Health over 6 s"]))


func test_face_and_hand_are_back_after_a_drink_or_a_hit() -> void:
	var eyes := _player.get_node(^"Armature/Skeleton3D/LeafHair")
	var hand := _player.equipment.right_hand
	_drink(VIPER)
	await wait_seconds(0.55)
	assert_gt(eyes.shut, 0.5, "eyes close while he drinks")
	await wait_seconds(0.35)
	assert_eq(hand.get_child_count(), 1, "the last bottle stays until he has lowered it")
	await wait_seconds(1.0)
	assert_eq(hand.get_child_count(), 0)
	assert_eq(eyes.shut, 0.0)
	(_player.state_machine.get_node(^"Drink") as DrinkState)._wait = 0.0
	_drink(GINGER)
	await wait_seconds(0.5)
	_player.state_machine.change_state(&"Hurt")
	await wait_seconds(0.5)
	assert_eq(eyes.shut, 0.0)
	assert_eq(_player.find_children("*", "DrinkPose", true, false).size(), 0)


func test_a_refused_tonic_shakes_its_own_slot_or_the_whole_bar() -> void:
	_player.equip(GINGER)
	_hotbar._highlight = 3
	_player.tonic_refused.emit()
	await wait_process_frames(3)
	assert_ne(_hotbar._slots[1].offset_transform_position.x, 0.0, "the tonic in the hand")
	assert_eq(_hotbar._slots[3].offset_transform_position.x, 0.0, "not the marked one")
	await wait_seconds(0.3)
	_bag({0: [GINGER, 2], 18: [&"rice_ball", 3]})
	_player.tonic_refused.emit()
	await wait_process_frames(3)
	for slot in _hotbar._slots:
		assert_ne(slot.offset_transform_position.x, 0.0, "not on the bar: all shake")
