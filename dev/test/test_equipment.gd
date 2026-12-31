extends GutTest

const STATS := preload("res://characters/player/player_stats.tres")

var _equipment: EquipmentComponent
var _stats: StatsComponent
var _right: Node3D
var _left: Node3D


func before_each() -> void:
	_stats = StatsComponent.new()
	_stats.base_stats = STATS
	add_child_autofree(_stats)
	_right = add_child_autofree(Node3D.new())
	_left = add_child_autofree(Node3D.new())
	_equipment = EquipmentComponent.new()
	_equipment.stats = _stats
	_equipment.right_hand = _right
	_equipment.left_hand = _left
	add_child_autofree(_equipment)


func _item(id: StringName, slot: StringName, attack := 0.0) -> EquipmentData:
	var item := EquipmentData.new()
	item.id = id
	item.slot = slot
	if attack != 0.0:
		var mod := StatModifier.new()
		mod.stat_name = "attack_power"
		mod.value = attack
		item.modifiers.append(mod)
	return item


func _model() -> PackedScene:
	var node := Node3D.new()
	var scene := PackedScene.new()
	scene.pack(node)
	node.free()
	return scene


func test_slot_dropdown_matches_the_component() -> void:
	for prop in EquipmentData.new().get_property_list():
		if prop["name"] == "slot":
			assert_eq(prop["type"], TYPE_STRING_NAME)
			assert_eq(prop["hint"], PROPERTY_HINT_ENUM)
			assert_eq(prop["hint_string"], ",".join(PackedStringArray(EquipmentComponent.SLOTS)))
			return
	fail_test("EquipmentData has no slot property")


func test_off_hand_item_stays_beside_a_main_hand_item() -> void:
	var sword := _item(&"t_sword", &"right_hand")
	var torch := _item(&"t_torch", &"left_hand")
	_equipment.equip(sword)
	_equipment.equip(torch)
	assert_eq(_equipment.get_equipped(&"right_hand"), sword)
	assert_eq(_equipment.get_equipped(&"left_hand"), torch)


func test_same_hand_replaces() -> void:
	var sword := _item(&"t_sword", &"right_hand")
	var mace := _item(&"t_mace", &"right_hand")
	_equipment.equip(sword)
	_equipment.equip(mace)
	assert_eq(_equipment.get_equipped(&"right_hand"), mace)
	assert_false(_equipment.is_equipped(sword))


func test_two_handed_clears_both_hands() -> void:
	var axe := _item(&"t_axe", &"both_hands")
	_equipment.equip(_item(&"t_sword", &"right_hand"))
	_equipment.equip(_item(&"t_torch", &"left_hand"))
	_equipment.equip(axe)
	assert_null(_equipment.get_equipped(&"right_hand"))
	assert_null(_equipment.get_equipped(&"left_hand"))
	assert_eq(_equipment.equipped_items(), [axe])


func test_one_handed_clears_a_two_handed_item() -> void:
	var torch := _item(&"t_torch", &"left_hand")
	_equipment.equip(_item(&"t_axe", &"both_hands"))
	_equipment.equip(torch)
	assert_null(_equipment.get_equipped(&"both_hands"))
	assert_eq(_equipment.equipped_items(), [torch])


func test_two_handed_model_goes_in_the_right_hand() -> void:
	var axe := _item(&"t_axe", &"both_hands")
	axe.model = _model()
	_equipment.equip(axe)
	assert_eq(_right.get_child_count(), 1)
	assert_eq(_left.get_child_count(), 0)
	_equipment.equip(_item(&"t_torch", &"left_hand"))
	await wait_process_frames(1)
	assert_eq(_right.get_child_count(), 0)


func test_modifiers_come_off_with_a_cleared_hand() -> void:
	var base := _stats.get_stat(StatNames.ATTACK_POWER)
	_equipment.equip(_item(&"t_sword", &"right_hand", 10.0))
	assert_eq(_stats.get_stat(StatNames.ATTACK_POWER), base + 10.0)
	_equipment.equip(_item(&"t_axe", &"both_hands", 25.0))
	assert_eq(_stats.get_stat(StatNames.ATTACK_POWER), base + 25.0)
	_equipment.equip(_item(&"t_torch", &"left_hand"))
	assert_eq(_stats.get_stat(StatNames.ATTACK_POWER), base)


func test_unknown_slot_is_refused() -> void:
	_equipment.equip(_item(&"t_tail", &"tail"))
	assert_push_error("t_tail has unknown slot tail")
	assert_true(_equipment.equipped_items().is_empty())


func test_unequip_all_empties_every_hand() -> void:
	_equipment.equip(_item(&"t_sword", &"right_hand"))
	_equipment.equip(_item(&"t_torch", &"left_hand"))
	watch_signals(_equipment)
	_equipment.unequip_all()
	assert_true(_equipment.equipped_items().is_empty())
	assert_signal_emit_count(_equipment, "equipment_changed", 2)
