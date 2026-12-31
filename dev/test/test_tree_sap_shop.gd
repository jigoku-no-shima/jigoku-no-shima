extends "res://dev/test/boss_yard.gd"

const SHOP := preload("res://shop/shop.tscn")
const STOCK := preload("res://shop/stocks/island_merchants.tres")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const TREE := preload("res://characters/enemies/cedar/cedar_tree.tscn")
const SAP := &"tree_sap"

var _bag: Dictionary
var _coins: Dictionary


func before_each() -> void:
	super()
	_bag = Inventory.save_state()
	_coins = Money.save_state()
	Inventory.load_state({})
	Money.set_balance(100)


func after_each() -> void:
	get_tree().paused = false
	Missions.load_state({"active": []})
	Inventory.load_state(_bag)
	Money.load_state(_coins)


func _row(shop: Node) -> int:
	return shop._for_sale.find_custom(func(entry: Dictionary) -> bool: return entry["item"].id == SAP)


func _shop_after(done: Array[String]) -> Node:
	Missions.load_state({"active": [], "done": done})
	var shop := SHOP.instantiate()
	_root.add_child(shop)
	shop.open(STOCK, "Shop")
	return shop


func test_no_sap_for_sale_before_he_is_beaten() -> void:
	assert_eq(_row(_shop_after(["lost_kairi", "field_work", "splinter"])), -1)


func test_a_full_bag_still_takes_the_one_sap_there_is() -> void:
	Inventory.load_state({"slots": range(20).map(func(_i: int) -> Dictionary: return {"count": 1, "id": "torch"})})
	var shop := _shop_after(["lost_kairi", "sticky_situation"])
	var row := _row(shop)
	assert_ne(row, -1)
	assert_eq(shop._most_to_buy(shop._for_sale[row]), 1)
	shop._trade(row, 1)
	assert_eq(Inventory.count(SAP), 1)
	assert_eq(Money.balance, 95)
	shop._trade(row, 1)
	assert_eq(Inventory.count(SAP), 1, "no second one")
	assert_eq(Money.balance, 95)
	assert_true(shop._rows[row].disabled)
	var saved: Dictionary = JSON.parse_string(JSON.stringify([shop.save_state(), Inventory.save_state()]))[0]
	shop.load_state(saved)
	assert_eq(shop._left(shop._sold, shop._for_sale[row]), 0, "not after loading either")
	assert_false(shop._wanted.any(func(entry: Dictionary) -> bool: return entry["item"].id == SAP), "nobody buys it back")


func test_bought_sap_brings_the_acorn_and_is_kept() -> void:
	var shop := _shop_after(["lost_kairi", "sticky_situation"])
	shop._trade(_row(shop), 1)
	shop.close()
	get_tree().paused = false
	var tree := TREE.instantiate()
	_root.add_child(tree)
	var player := PLAYER_SCENE.instantiate() as Player
	player.position = Vector3(0.3, 0.05, -1.6)
	_root.add_child(player)
	await wait_physics_frames(5)
	for i in 6:
		tree.touch(player)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not tree.is_busy(), 14.0))
		assert_eq(tree._acorn_seen, true)
	assert_eq(Inventory.count(SAP), 1)
