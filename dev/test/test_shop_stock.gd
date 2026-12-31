extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const FISH := Fixtures.FISH
const SWORD := Fixtures.SWORD
const KEY := Fixtures.KEY


const RELIC := &"test_relic"
const REWARD := &"test_reward"


func before_all() -> void:
	Fixtures.register_items()
	if not Items.exists(RELIC):
		var relic := Fixtures.make(RELIC, ItemData.Category.TOOL, 1, 40, 20)
		relic.sellable = false
		Items.register(relic)
	if not Items.exists(REWARD):
		var reward := Fixtures.make(REWARD, ItemData.Category.TOOL, 1, 40, 20)
		reward.buyable = false
		Items.register(reward)


func _entry(id: StringName, price := 0, limit := 0) -> StockEntry:
	var entry := StockEntry.new()
	entry.item_id = id
	entry.price = price
	entry.limit = limit
	return entry


func _stock(sells: Array, buys: Array = []) -> ShopStock:
	var stock := ShopStock.new()
	stock.id = &"test_stock"
	stock.sells.assign(sells)
	stock.buys.assign(buys)
	return stock


func _ids(rows: Array[Dictionary]) -> Array:
	return rows.map(func(row: Dictionary) -> StringName: return row["item"].id)


func test_zero_price_falls_back_to_the_items_own() -> void:
	var stock := _stock([_entry(FISH)], [_entry(FISH)])
	assert_eq(stock.sell_rows()[0]["price"], 10, "buy_price when selling")
	assert_eq(stock.buy_rows()[0]["price"], 4, "sell_price when buying")


func test_merchant_price_beats_the_items_own() -> void:
	var stock := _stock([_entry(FISH, 25)], [_entry(SWORD, 30)])
	assert_eq(stock.sell_rows()[0]["price"], 25)
	assert_eq(stock.buy_rows()[0]["price"], 30)


func test_rows_keep_list_order_and_limits() -> void:
	var rows := _stock([_entry(SWORD, 0, 2), _entry(FISH)]).sell_rows()
	assert_eq(_ids(rows), [SWORD, FISH])
	assert_eq(rows[0]["limit"], 2)
	assert_eq(rows[1]["limit"], 0)


func test_unknown_item_left_out() -> void:
	var rows := _stock([_entry(&"ghost"), _entry(FISH)]).sell_rows()
	assert_eq(_ids(rows), [FISH])
	assert_push_error("unknown item ghost in sells")


func test_same_item_twice_keeps_the_first() -> void:
	var rows := _stock([_entry(FISH, 12), _entry(FISH, 20)]).sell_rows()
	assert_eq(rows.size(), 1)
	assert_eq(rows[0]["price"], 12)
	assert_push_error("test_fish twice in sells")


func test_free_item_left_out() -> void:
	assert_eq(_stock([_entry(KEY)]).sell_rows(), [])
	assert_push_error("price 0 on test_key in sells")


func test_negative_price_left_out() -> void:
	assert_eq(_stock([], [_entry(FISH, -5)]).buy_rows(), [])
	assert_push_error("price -5 on test_fish in buys")


func test_negative_limit_left_out() -> void:
	assert_eq(_stock([_entry(FISH, 0, -1)]).sell_rows(), [])
	assert_push_error("negative limit on test_fish in sells")


func test_empty_entry_left_out() -> void:
	var rows := _stock([null, _entry(FISH)]).sell_rows()
	assert_eq(_ids(rows), [FISH])
	assert_push_error("empty entry in sells")


func test_mission_item_sold_but_never_bought() -> void:
	var stock := _stock([_entry(KEY, 15)], [_entry(KEY, 5)])
	assert_eq(_ids(stock.sell_rows()), [KEY])
	assert_eq(stock.buy_rows(), [])
	assert_push_error("mission item test_key in buys")


func test_unsellable_item_sold_but_never_bought() -> void:
	var stock := _stock([_entry(RELIC)], [_entry(RELIC, 10), _entry(FISH)])
	assert_eq(_ids(stock.sell_rows()), [RELIC], "merchant can still sell it")
	assert_eq(_ids(stock.buy_rows()), [FISH])
	assert_push_error("test_relic is not sellable, left out of buys")


func test_unbuyable_item_bought_but_never_sold() -> void:
	var stock := _stock([_entry(REWARD), _entry(FISH)], [_entry(REWARD)])
	assert_eq(_ids(stock.sell_rows()), [FISH])
	assert_eq(_ids(stock.buy_rows()), [REWARD], "merchant can still buy it")
	assert_push_error("test_reward is not buyable, left out of sells")


func test_items_are_buyable_and_sellable_unless_unticked() -> void:
	var item := ItemData.new()
	assert_true(item.buyable)
	assert_true(item.sellable)


func test_buying_at_selling_price_warns() -> void:
	var stock := _stock([_entry(FISH)], [_entry(FISH, 10)])
	assert_eq(stock.buy_rows().size(), 1, "row still shows")
	assert_push_warning("buys test_fish for 10, sells it for 10")


func test_buying_below_selling_price_is_quiet() -> void:
	_stock([_entry(FISH)], [_entry(FISH), _entry(SWORD, 100)]).buy_rows()
	assert_push_warning_count(0)
