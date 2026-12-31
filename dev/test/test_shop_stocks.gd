extends GutTest

const STOCK_DIR := "res://shop/stocks/"
const Fixtures := preload("res://dev/test/fixtures.gd")
const FISH := Fixtures.FISH


func before_all() -> void:
	Fixtures.register_items()


## Every merchant file in the stocks folder. Empty if there is none
func _stock_files() -> Array[ShopStock]:
	var stocks: Array[ShopStock] = []
	if not DirAccess.dir_exists_absolute(STOCK_DIR):
		return stocks
	for file in DirAccess.get_files_at(STOCK_DIR):
		if file.ends_with(".tres"):
			stocks.append(load(STOCK_DIR + file) as ShopStock)
	return stocks


## Shared ids, and items one merchant buys for at least another's price
func _problems(stocks: Array[ShopStock]) -> Array[String]:
	var problems: Array[String] = []
	var seen := {}
	var cheapest := {}
	var dearest := {}
	for stock in stocks:
		if seen.has(stock.id):
			problems.append("two stocks share id %s, so they share limits" % stock.id)
		seen[stock.id] = true
		var sells := stock.sell_rows()
		var buys := stock.buy_rows()
		for row in sells:
			var id: StringName = row["item"].id
			if not cheapest.has(id) or row["price"] < cheapest[id][0]:
				cheapest[id] = [row["price"], stock.id]
		for row in buys:
			var id: StringName = row["item"].id
			if not dearest.has(id) or row["price"] > dearest[id][0]:
				dearest[id] = [row["price"], stock.id]
	for id in dearest:
		if cheapest.has(id) and dearest[id][0] >= cheapest[id][0]:
			problems.append("%s buys %s for %d, %s sells it for %d" % [dearest[id][1], id, dearest[id][0], cheapest[id][1], cheapest[id][0]])
	return problems


func _entry(id: StringName, price := 0) -> StockEntry:
	var entry := StockEntry.new()
	entry.item_id = id
	entry.price = price
	return entry


func _stock(id: StringName, sells: Array, buys: Array = []) -> ShopStock:
	var stock := ShopStock.new()
	stock.id = id
	stock.sells.assign(sells)
	stock.buys.assign(buys)
	return stock


func test_every_merchant_file_passes() -> void:
	var stocks := _stock_files()
	if stocks.is_empty():
		pending("No merchant files in shop/stocks/ yet")
		return
	assert_eq(_problems(stocks), [])


func test_shared_id_is_caught() -> void:
	var problems := _problems([_stock(&"a", [_entry(FISH)]), _stock(&"a", [_entry(FISH)])])
	assert_eq(problems, ["two stocks share id a, so they share limits"])


func test_buying_for_another_merchants_price_is_caught() -> void:
	var problems := _problems([_stock(&"a", [_entry(FISH)]), _stock(&"b", [], [_entry(FISH, 10)])])
	assert_eq(problems, ["b buys test_fish for 10, a sells it for 10"])


func test_buying_below_every_selling_price_passes() -> void:
	assert_eq(_problems([_stock(&"a", [_entry(FISH)]), _stock(&"b", [], [_entry(FISH)])]), [])
