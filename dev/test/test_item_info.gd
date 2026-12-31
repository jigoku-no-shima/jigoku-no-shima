extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const PEBBLE := &"test_pebble"
const LONG_NOTE := &"test_long_note"
const CAP_A := &"test_cap_a"
const CAP_B := &"test_cap_b"
const PAIRS := [&"sword", &"katana", &"axe", &"oni_club", &"shield", &"iron_shield", &"torch", &"hat", &"samurai_helmet", &"rice_ball"]

var _player: Player
var _card: ItemInfo


func before_all() -> void:
	if not Items.exists(PEBBLE):
		var pebble := Fixtures.make(PEBBLE, ItemData.Category.CROP)
		pebble.display_name = "Pebble"
		pebble.description = "A smooth stone."
		Items.register(pebble)
	if not Items.exists(LONG_NOTE):
		var note := Fixtures.make(LONG_NOTE, ItemData.Category.CROP)
		note.display_name = "Note"
		note.description = "A long note that has to wrap over several lines to fit inside the card."
		Items.register(note)
	for id in [CAP_A, CAP_B]:
		if not Items.exists(id):
			var cap := EquipmentData.new()
			cap.id = id
			cap.display_name = "Cap"
			cap.category = ItemData.Category.TOOL
			cap.max_stack = 1
			cap.slot = &"head"
			var mod := StatModifier.new()
			mod.stat_name = "max_health"
			mod.value = 10.0
			cap.modifiers.append(mod)
			Items.register(cap)


func before_each() -> void:
	_player = add_child_autofree(PLAYER_SCENE.instantiate())
	_card = add_child_autofree(ItemInfo.new())


func _show(id: StringName, beside := Rect2(100, 100, 64, 64)) -> PackedStringArray:
	_card.show_item(Items.get_item(id), beside)
	return _card.lines()


func _color_of(text: String) -> Color:
	for row in _card._box.get_children():
		if row is HBoxContainer:
			var parts := PackedStringArray()
			for part: Label in row.get_children():
				parts.append(part.text)
			if " ".join(parts) == text:
				var bold: Label = row.get_child(0) if row.get_child(0).get_theme_font(&"font") == ItemInfo.BOLD else row.get_child(1)
				return bold.get_theme_color(&"font_color")
	return Color.TRANSPARENT


func test_gear_shows_name_kind_and_bonus() -> void:
	assert_eq(_show(&"katana"), PackedStringArray(["Katana", "Two hands · Weak block", "+50 Attack", "A curved blade, sharper than it looks."]))


func test_shield_shows_its_parry_window() -> void:
	assert_eq(_show(&"iron_shield"), PackedStringArray(["Iron Shield", "Shield", "0.35 s Parry window", "A heavy iron shield."]))


func test_card_compares_with_what_it_would_replace() -> void:
	Fixtures.equip(_player, &"sword")
	var lines := _show(&"katana")
	assert_eq(lines.slice(3), PackedStringArray(["vs Sword", "+38 Attack", "A curved blade, sharper than it looks."]))
	assert_eq(_color_of("+38 Attack"), ItemInfo.BETTER)


func test_two_hands_compare_with_both_hands() -> void:
	Fixtures.equip(_player, &"sword")
	Fixtures.equip(_player, &"shield")
	var lines := _show(&"oni_club")
	assert_eq(lines.slice(3), PackedStringArray(["vs Sword and Shield", "+37 Attack", "-0.25 s Parry window", "A spiked iron club. Oni fight with these."]))
	assert_eq(_color_of("-0.25 s Parry window"), ItemInfo.WORSE)


func test_worn_item_says_equipped() -> void:
	Fixtures.equip(_player, &"samurai_helmet")
	assert_eq(_show(&"samurai_helmet"), PackedStringArray(["Samurai Helmet", "Hat", "+60 Max Health", "Equipped", "A black samurai helmet with a gold moon on top."]))


func test_head_item_compares_every_stat_it_changes() -> void:
	Fixtures.equip(_player, &"monk_hood")
	var lines := _show(&"samurai_helmet")
	assert_eq(lines.slice(3), PackedStringArray(["vs Monk Hood", "+60 Max Health", "-50 Max Stamina", "A black samurai helmet with a gold moon on top."]))


func test_same_stats_say_no_change() -> void:
	Fixtures.equip(_player, CAP_A)
	assert_eq(_show(CAP_B).slice(3), PackedStringArray(["vs Cap", "No change"]))


func test_food_heals_and_never_compares() -> void:
	Fixtures.equip(_player, &"sword")
	assert_eq(_show(&"rice_ball"), PackedStringArray(["Rice Ball", "Food", "Heals 30", "+30 Stamina", "Salted rice wrapped in seaweed."]))


func test_drop_shows_its_kind_only() -> void:
	assert_eq(_show(&"gaki_tooth"), PackedStringArray(["Gaki Tooth", "Enemy drop", "Pulled from a hungry ghost."]))


func test_description_shows_last() -> void:
	assert_eq(_show(PEBBLE), PackedStringArray(["Pebble", "A smooth stone."]))


func test_long_description_wraps_to_the_card_width_at_once() -> void:
	_show(LONG_NOTE)
	var first := _card.size
	await wait_process_frames(2)
	assert_eq(_card.size, first, "size settled before layout")
	assert_eq(_card.size, _card.get_combined_minimum_size(), "no spare height")
	assert_lt(first.x, 260.0, "wraps instead of growing wide")


func test_card_sits_right_of_the_slot() -> void:
	_show(&"katana", Rect2(100, 120, 64, 64))
	assert_eq(_card.global_position, Vector2(100 + 64 + ItemInfo.GAP, 120))


func test_card_flips_left_near_the_right_edge() -> void:
	var view := _card.get_viewport_rect().size
	var slot := Rect2(view.x - 80, 120, 64, 64)
	_show(&"katana", slot)
	assert_almost_eq(_card.global_position.x + _card.size.x, slot.position.x - ItemInfo.GAP, 0.01)


func test_card_stays_above_the_bottom_edge() -> void:
	var view := _card.get_viewport_rect().size
	_show(&"oni_club", Rect2(100, view.y - 30, 64, 64))
	assert_almost_eq(_card.global_position.y + _card.size.y, view.y - ItemInfo.EDGE, 0.01)


func test_card_takes_no_mouse() -> void:
	_show(&"katana")
	assert_eq(_card.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for node in _card.find_children("*", "Control", true, false):
		assert_eq((node as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, node.name)


func test_replaced_items_match_what_equip_takes_off() -> void:
	for first: StringName in PAIRS:
		for second: StringName in PAIRS:
			Inventory.load_state({})
			_player.unequip()
			Fixtures.equip(_player, first)
			var held := _player.equipment.equipped_items()
			var expected := ItemInfo.replaced_by(Items.get_item(second) as EquipmentData, _player.equipment)
			Fixtures.equip(_player, second)
			var removed: Array[EquipmentData] = []
			for item in held:
				if not _player.equipment.is_equipped(item):
					removed.append(item)
			if second == first:
				continue
			assert_eq(removed, expected, "%s then %s" % [first, second])


func test_armor_card_names_its_slot() -> void:
	assert_eq(_show(&"shin_guards"), PackedStringArray(["Shin Guards", "Legs", "+15 Max Health", "Iron plates that protect your shins."]))
	assert_eq(_show(&"samurai_armor")[1], "Armor")
	assert_eq(_show(&"travel_boots")[1], "Feet")


func test_every_catalog_item_has_a_description() -> void:
	var checked := 0
	for item in Items.all():
		if item.resource_path.begins_with("res://systems/items/data/"):
			assert_ne(item.description, "", String(item.id))
			checked += 1
	assert_eq(checked, 48, "every item file was checked")
