extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const STOCK := preload("res://shop/stocks/island_merchants.tres")
const GENZO_STOCK := preload("res://shop/stocks/genzo.tres")
const GEAR := {
	&"katana": [&"both_hands", ItemData.Category.WEAPON, StatNames.ATTACK_POWER, 50.0, 500],
	&"oni_club": [&"both_hands", ItemData.Category.WEAPON, StatNames.ATTACK_POWER, 49.0, 200],
	&"iron_shield": [&"left_hand", ItemData.Category.TOOL, &"", 0.0, 140],
	&"monk_hood": [&"head", ItemData.Category.TOOL, StatNames.MAX_STAMINA, 50.0, 60],
	&"samurai_helmet": [&"head", ItemData.Category.TOOL, StatNames.MAX_HEALTH, 60.0, 200],
	&"oni_mask": [&"head", ItemData.Category.TOOL, StatNames.ATTACK_POWER, 5.0, 150],
}

const ARMOR := {
	&"samurai_armor": [&"chest", StatNames.MAX_HEALTH, 25.0],
	&"shin_guards": [&"legs", StatNames.MAX_HEALTH, 15.0],
	&"travel_boots": [&"feet", StatNames.MAX_STAMINA, 30.0],
}

var _player: Player


func before_each() -> void:
	_player = add_child_autofree(PLAYER_SCENE.instantiate())


func after_all() -> void:
	Inventory.load_state({})


func _gear(id: StringName) -> EquipmentData:
	return Items.get_item(id) as EquipmentData


func _holder(id: StringName) -> Node3D:
	var item := _gear(id)
	var point := item.slot if item.attach_point == &"slot" else item.attach_point
	match point:
		&"left_hand":
			return _player.equipment.left_hand
		&"both_hands":
			return _player.equipment.weapon_grip
		&"head":
			return _player.equipment.head
		&"waist_left":
			return _player.equipment.waist_left
	return _player.equipment.right_hand


func test_new_gear_is_registered_as_equipment() -> void:
	for id: StringName in GEAR:
		var item := _gear(id)
		assert_not_null(item, String(id))
		if item == null:
			continue
		assert_eq(item.slot, GEAR[id][0], String(id))
		assert_eq(item.category, GEAR[id][1], String(id))
		assert_eq(item.max_stack, 1, String(id))
		assert_true(item.buyable and item.sellable, String(id))


func test_each_item_gives_its_bonus_and_takes_it_back() -> void:
	for id: StringName in GEAR:
		var stat: StringName = GEAR[id][2]
		if stat == &"":
			continue
		var base := _player.stats.get_stat(stat)
		Fixtures.equip(_player, id)
		assert_eq(_player.stats.get_stat(stat), base + GEAR[id][3], String(id))
		_player.unequip_item(id)
		assert_eq(_player.stats.get_stat(stat), base, String(id))


func test_fishing_hat_matches_the_samurai_helmet_and_no_shop_trades_it() -> void:
	var base := _player.stats.get_stat(StatNames.MAX_HEALTH)
	Fixtures.equip(_player, &"samurai_helmet")
	var helmet := _player.stats.get_stat(StatNames.MAX_HEALTH)
	Fixtures.equip(_player, &"fishing_hat")
	assert_gt(helmet, base)
	assert_eq(_player.stats.get_stat(StatNames.MAX_HEALTH), helmet)
	var worn := _player.equipment.head.get_child(-1)
	assert_eq(worn.find_children("*", "MeshInstance3D", true, false).size(), 1)
	for stock: ShopStock in [STOCK, GENZO_STOCK]:
		for row in stock.sell_rows() + stock.buy_rows():
			assert_ne(row["item"].id, &"fishing_hat")


func test_iron_shield_parries_longer_than_the_wooden_one() -> void:
	Fixtures.equip(_player, &"iron_shield")
	assert_eq(_player.parry_window(), 0.35)
	Fixtures.equip(_player, &"shield")
	assert_eq(_player.parry_window(), 0.25)


func test_each_model_shows_where_it_is_worn() -> void:
	for id: StringName in GEAR:
		var hand := _holder(id)
		var before := hand.get_child_count()
		Fixtures.equip(_player, id)
		assert_eq(hand.get_child_count(), before + 1, String(id))
		var model := hand.get_child(hand.get_child_count() - 1)
		assert_gt(model.find_children("*", "MeshInstance3D", true, false).size(), 0, String(id))
		_player.unequip_item(id)
		await wait_process_frames(1)


func test_oni_club_takes_both_hands() -> void:
	Fixtures.equip(_player, &"katana")
	Fixtures.equip(_player, &"iron_shield")
	Fixtures.equip(_player, &"oni_club")
	assert_eq(_player.equipment.equipped_items(), [_gear(&"oni_club")])


func test_one_head_item_at_a_time() -> void:
	var stamina := _player.stats.get_stat(StatNames.MAX_STAMINA)
	Fixtures.equip(_player, &"monk_hood")
	Fixtures.equip(_player, &"samurai_helmet")
	assert_eq(_player.equipment.get_equipped(&"head").id, &"samurai_helmet")
	assert_eq(_player.stats.get_stat(StatNames.MAX_STAMINA), stamina)


func test_head_item_keeps_the_oni_club_but_a_shield_replaces_it() -> void:
	Fixtures.equip(_player, &"oni_club")
	Fixtures.equip(_player, &"samurai_helmet")
	assert_eq(_player.equipment.get_equipped(&"both_hands"), _gear(&"oni_club"))
	assert_eq(_player.equipment.get_equipped(&"head"), _gear(&"samurai_helmet"))
	Fixtures.equip(_player, &"iron_shield")
	assert_null(_player.equipment.get_equipped(&"both_hands"))
	assert_eq(_player.equipment.get_equipped(&"head"), _gear(&"samurai_helmet"))


func test_merchants_sell_new_gear_at_agreed_prices_and_never_buy_it() -> void:
	var sells := {}
	for entry in STOCK.sells:
		sells[entry.item_id] = entry.price
	var buys := _bought()
	for id: StringName in GEAR:
		assert_eq(sells.get(id), GEAR[id][4], String(id))
		assert_false(buys.has(id), String(id))


func _bought() -> Dictionary:
	var buys := {}
	for stock: ShopStock in [STOCK, GENZO_STOCK]:
		for row in stock.buy_rows():
			buys[row["item"].id] = row["price"]
	return buys


func test_new_gear_comes_back_after_load() -> void:
	for worn: Array in [[&"katana", &"oni_mask"], [&"iron_shield", &"oni_mask"]]:
		var slots := []
		slots.resize(Inventory.capacity())
		slots.fill({})
		for i in worn.size():
			slots[i] = {"id": String(worn[i]), "count": 1}
		Inventory.load_state({"slots": slots})
		_player.unequip()
		for id: StringName in worn:
			Fixtures.equip(_player, id)
		var data := _player.save_state()
		_player.unequip()
		_player.load_state(data)
		for id: StringName in worn:
			assert_eq(_player.equipment.get_equipped(_gear(id).slot), _gear(id), String(id))


func _bones(slot: StringName) -> Array[BoneAttachment3D]:
	var equipment := _player.equipment
	var bones: Array[BoneAttachment3D] = []
	match slot:
		&"chest":
			bones.append(equipment.body)
		&"legs":
			bones.append_array([equipment.left_leg, equipment.right_leg])
		&"feet":
			bones.append_array([equipment.left_foot, equipment.right_foot])
	return bones


func test_armor_is_registered_as_worn_gear() -> void:
	for id: StringName in ARMOR:
		var item := _gear(id)
		assert_not_null(item, String(id))
		if item == null:
			continue
		assert_eq(item.slot, ARMOR[id][0], String(id))
		assert_eq(item.category, ItemData.Category.TOOL, String(id))
		assert_eq(item.max_stack, 1, String(id))
		assert_true(item.buyable and item.sellable, String(id))
		assert_not_null(item.icon, String(id))
		assert_ne(item.description, "", String(id))


func test_armor_gives_its_bonus_and_takes_it_back() -> void:
	for id: StringName in ARMOR:
		var stat: StringName = ARMOR[id][1]
		var base := _player.stats.get_stat(stat)
		Fixtures.equip(_player, id)
		assert_eq(_player.stats.get_stat(stat), base + ARMOR[id][2], String(id))
		_player.unequip_item(id)
		assert_eq(_player.stats.get_stat(stat), base, String(id))


func test_armor_puts_a_piece_on_each_bone_and_takes_them_all_off() -> void:
	for id: StringName in ARMOR:
		var bones := _bones(ARMOR[id][0])
		var before: Array[int] = []
		for bone in bones:
			before.append(bone.get_child_count())
		Fixtures.equip(_player, id)
		for i in bones.size():
			assert_eq(bones[i].get_child_count(), before[i] + 1, "%s on %s" % [id, bones[i].bone_name])
			var piece := bones[i].get_child(bones[i].get_child_count() - 1)
			var meshes := piece.find_children("*", "MeshInstance3D", true, false)
			assert_true(piece is MeshInstance3D or not meshes.is_empty(), "%s piece has a mesh" % id)
			if bones.size() == 2:
				assert_true(String(piece.name).ends_with("_l" if i == 0 else "_r"), "%s side %d" % [id, i])
		_player.unequip_item(id)
		await wait_process_frames(1)
		for i in bones.size():
			assert_eq(bones[i].get_child_count(), before[i], "%s off %s" % [id, bones[i].bone_name])


func test_armor_stays_on_through_weapon_swaps() -> void:
	for id: StringName in ARMOR:
		Fixtures.equip(_player, id)
	Fixtures.equip(_player, &"oni_club")
	Fixtures.equip(_player, &"sword")
	Fixtures.equip(_player, &"iron_shield")
	for id: StringName in ARMOR:
		assert_eq(_player.equipment.get_equipped(ARMOR[id][0]), _gear(id), String(id))


func test_armor_comes_back_after_load() -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	var i := 0
	for id: StringName in ARMOR:
		slots[i] = {"id": String(id), "count": 1}
		i += 1
	Inventory.load_state({"slots": slots})
	for id: StringName in ARMOR:
		Fixtures.equip(_player, id)
	var data := _player.save_state()
	_player.unequip()
	_player.load_state(data)
	for id: StringName in ARMOR:
		assert_eq(_player.equipment.get_equipped(ARMOR[id][0]), _gear(id), String(id))


func test_merchants_sell_armor_at_agreed_prices_and_never_buy_it() -> void:
	var prices := {&"samurai_armor": 250, &"shin_guards": 60, &"travel_boots": 120}
	var sells := {}
	for entry in STOCK.sells:
		sells[entry.item_id] = entry.price
	var buys := _bought()
	for id: StringName in prices:
		assert_eq(sells.get(id), prices[id], String(id))
		assert_false(buys.has(id), String(id))
