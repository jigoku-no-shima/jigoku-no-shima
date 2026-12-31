extends GutTest

const NPC_SCENE := preload("res://characters/npcs/npc.tscn")
const MERCHANT_SCENE := preload("res://characters/npcs/genzo.tscn")
const SHOP_SCENE := preload("res://shop/shop.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")

var _shop: Node


func before_all() -> void:
	Fixtures.register_items()


func before_each() -> void:
	_clear_dialogue()
	_shop = add_child_autofree(SHOP_SCENE.instantiate())


func after_each() -> void:
	get_tree().paused = false
	_clear_dialogue()


func _clear_dialogue() -> void:
	Dialogue.hide_dialogue()
	for label in Dialogue.option_box.get_children():
		label.free()


func _stock() -> ShopStock:
	var entry := StockEntry.new()
	entry.item_id = Fixtures.FISH
	var stock := ShopStock.new()
	stock.id = &"test_merchant"
	stock.sells.assign([entry])
	return stock


func _npc(stock: ShopStock, options: Array[String], chat: Array[String] = []) -> NPC:
	var npc: NPC = NPC_SCENE.instantiate()
	npc.display_name = "Hana"
	npc.shop_stock = stock
	npc.options = options
	npc.conversation = chat
	return add_child_autofree(npc)


func _talk_and_pick(npc: NPC, player: Player, index: int) -> void:
	npc.start_dialogue(player)
	npc.begin_talking()
	Dialogue.hide_dialogue()
	Dialogue.choice_made.emit(index)


func test_shop_option_opens_shop_on_merchant_camera() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var npc := _npc(_stock(), ["Shop", "Goodbye"])
	_talk_and_pick(npc, player, 0)
	assert_true(_shop.visible)
	assert_true(npc.dialogue_camera.current)
	assert_eq(_shop.get_node("Screen/NameCard/Name").text, "Hana")
	get_tree().paused = false
	_shop.close()
	assert_true(player.camera.current, "player camera back after close")


func test_other_option_leaves_shop_shut() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var npc := _npc(_stock(), ["Shop", "Goodbye"])
	_talk_and_pick(npc, player, 1)
	assert_false(_shop.visible)
	assert_true(await wait_until(func() -> bool: return player.camera.current, 1.5), "the picture glides back to him")


func test_stock_without_shop_option_reports_error() -> void:
	_npc(_stock(), ["Goodbye"])
	assert_push_error("has a shop stock but no Shop option")


func test_shop_option_without_stock_reports_error() -> void:
	_npc(null, ["Shop", "Goodbye"])
	assert_push_error("has a Shop option but no shop stock")


func test_genzo_is_set_up_as_a_merchant() -> void:
	var genzo: NPC = add_child_autofree(MERCHANT_SCENE.instantiate())
	assert_eq(genzo.display_name, "Genzo")
	assert_eq(genzo.shop_stock.id, &"genzo")
	assert_has(genzo.options, "Shop")
	assert_eq(genzo.conversation, [] as Array[String])
	assert_eq(genzo.track_range, 0.0)
	var anim: AnimationPlayer = genzo.get_node("Model/AnimationPlayer")
	assert_true(anim.has_animation(anim.autoplay), "idle exists")


func test_stock_with_conversation_reports_error() -> void:
	_npc(_stock(), ["Shop", "Goodbye"], ["Welcome, traveler."])
	assert_push_error("Shop option never shows")
