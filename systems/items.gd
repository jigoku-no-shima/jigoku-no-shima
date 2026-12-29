## Catalog of every item the game knows by id
extends Node

# One preload per item file
const _ITEMS: Array = [
	preload("res://systems/items/temp_cube.tres"),
	preload("res://systems/items/data/sword.tres"),
	preload("res://systems/items/data/torch.tres"),
	preload("res://systems/items/data/hat.tres"),
	preload("res://systems/items/data/shield.tres"),
	preload("res://systems/items/data/axe.tres"),
	preload("res://systems/items/data/katana.tres"),
	preload("res://systems/items/data/destiny_sword.tres"),
	preload("res://systems/items/data/oni_club.tres"),
	preload("res://systems/items/data/iron_shield.tres"),
	preload("res://systems/items/data/monk_hood.tres"),
	preload("res://systems/items/data/samurai_helmet.tres"),
	preload("res://systems/items/data/oni_mask.tres"),
	preload("res://systems/items/data/samurai_armor.tres"),
	preload("res://systems/items/data/shin_guards.tres"),
	preload("res://systems/items/data/travel_boots.tres"),
	preload("res://systems/items/data/gaki_tooth.tres"),
	preload("res://systems/items/data/akaname_tongue.tres"),
	preload("res://systems/items/data/samishi_bone.tres"),
	preload("res://systems/items/data/onibi_ember.tres"),
	preload("res://systems/items/data/boss_trophy.tres"),
	preload("res://systems/items/data/mezu_shackle.tres"),
	preload("res://systems/items/data/giant_tongue.tres"),
	preload("res://systems/items/data/gate_seal.tres"),
	preload("res://systems/items/data/bone_charm.tres"),
	preload("res://systems/items/data/wreck_plank.tres"),
	preload("res://systems/items/data/toy_boat.tres"),
	preload("res://systems/items/data/paper_lantern.tres"),
	preload("res://systems/items/data/smithing_cube.tres"),
	preload("res://systems/items/data/frog_hat.tres"),
	preload("res://systems/items/data/tree_sap.tres"),
	preload("res://systems/items/data/baby_doll.tres"),
	preload("res://systems/items/data/cliff_flower.tres"),
	preload("res://systems/items/data/rice_ball.tres"),
	preload("res://systems/items/data/stew.tres"),
	preload("res://systems/items/data/sushi.tres"),
	preload("res://systems/items/data/rice_hat.tres"),
	preload("res://systems/items/data/fishing_hat.tres"),
	preload("res://systems/items/data/halo.tres"),
	preload("res://systems/items/data/tanto.tres"),
	preload("res://systems/items/data/naginata.tres"),
	preload("res://systems/items/data/wooden_mallet.tres"),
	preload("res://systems/items/data/twin_sickles.tres"),
	preload("res://systems/items/data/painting_gate.tres"),
	preload("res://systems/items/data/painting_bamboo.tres"),
	preload("res://systems/items/data/painting_cart.tres"),
	preload("res://systems/items/data/mugwort_tonic.tres"),
	preload("res://systems/items/data/ginger_tonic.tres"),
	preload("res://systems/items/data/viper_tonic.tres"),
]

var _by_id: Dictionary = {}

func _ready() -> void:
	for entry in _ITEMS:
		var item := entry as ItemData
		if item == null:
			push_error("Items: not an ItemData: %s" % entry)
			continue
		register(item)

## Checks then stores one item. False if rejected
func register(item: ItemData) -> bool:
	if item == null:
		push_error("Items.register: null item")
		return false
	if item.id == &"":
		push_error("Items.register: empty id in %s" % (item.resource_path if item.resource_path != "" else "unsaved item"))
		return false
	if _by_id.has(item.id):
		push_error("Items.register: duplicate id %s" % item.id)
		return false
	if item.category == ItemData.Category.UNSET or ItemData.Category.find_key(item.category) == null:
		push_error("Items.register: category unset or unknown (%d) on %s" % [item.category, item.id])
		return false
	if item.buy_price < 0 or item.sell_price < 0:
		push_error("Items.register: negative price on %s" % item.id)
		return false
	if item.max_stack < 1:
		push_error("Items.register: max_stack below 1 on %s" % item.id)
		return false
	if item.buy_price > 0 and item.sell_price >= item.buy_price:
		push_warning("Items.register: %s sells for %d, buys for %d" % [item.id, item.sell_price, item.buy_price])
	_by_id[item.id] = item
	return true

## True if the id is a known item
func exists(id: StringName) -> bool:
	return _by_id.has(id)

## Item for an id. Null and an error if unknown
func get_item(id: StringName) -> ItemData:
	if not _by_id.has(id):
		push_error("Items.get_item: unknown id %s" % id)
		return null
	return _by_id[id]

## Every registered item
func all() -> Array[ItemData]:
	var items: Array[ItemData] = []
	items.assign(_by_id.values())
	return items
