## One merchant: what it sells and buys, at its own prices
class_name ShopStock
extends Resource

## Save key for this merchant's counts. Renaming it resets every limit
@export var id: StringName = &""
## What player can buy here
@export var sells: Array[StockEntry] = []
## What player can sell here
@export var buys: Array[StockEntry] = []
## Sell tab lists only the items the player has. With none it's empty
@export var sell_list_held_only: bool = false

## List good sells rows, each item, price, limit. Skip bad ones with error
func sell_rows() -> Array[Dictionary]:
	return _rows(sells, true)

## List good buys rows like sell_rows. Warn if one pays its selling price or more
func buy_rows() -> Array[Dictionary]:
	var rows := _rows(buys, false)
	for row in rows:
		var item: ItemData = row["item"]
		var sold_at := _selling_price(item)
		if sold_at > 0 and row["price"] >= sold_at:
			push_warning("ShopStock %s: buys %s for %d, sells it for %d" % [id, item.id, row["price"], sold_at])
	return rows

## Check each entry then build its row. Skip bad ones with error
func _rows(entries: Array[StockEntry], selling: bool) -> Array[Dictionary]:
	var list := "sells" if selling else "buys"
	var rows: Array[Dictionary] = []
	var seen := {}
	for entry in entries:
		if entry == null:
			push_error("ShopStock %s: empty entry in %s, left out" % [id, list])
			continue
		if entry.unlocked_by_mission != &"" and not Missions.is_done(entry.unlocked_by_mission):
			continue
		if not Items.exists(entry.item_id):
			push_error("ShopStock %s: unknown item %s in %s, left out" % [id, entry.item_id, list])
			continue
		if seen.has(entry.item_id):
			push_error("ShopStock %s: %s twice in %s, left out" % [id, entry.item_id, list])
			continue
		seen[entry.item_id] = true
		var item := Items.get_item(entry.item_id)
		if not selling and item.category == ItemData.Category.MISSION:
			push_error("ShopStock %s: mission item %s in buys, left out" % [id, item.id])
			continue
		if selling and not item.buyable:
			push_error("ShopStock %s: %s is not buyable, left out of sells" % [id, item.id])
			continue
		if not selling and not item.sellable:
			push_error("ShopStock %s: %s is not sellable, left out of buys" % [id, item.id])
			continue
		var price := _price(entry, item, selling)
		# Money.spend(0) fails, so free item could never be bought
		if price < 1:
			push_error("ShopStock %s: price %d on %s in %s, left out" % [id, price, item.id, list])
			continue
		if entry.limit < 0:
			push_error("ShopStock %s: negative limit on %s in %s, left out" % [id, item.id, list])
			continue
		rows.append({"item": item, "price": price, "limit": entry.limit})
	return rows

## Pick entry's own price, or item's if 0
func _price(entry: StockEntry, item: ItemData, selling: bool) -> int:
	if entry.price != 0:
		return entry.price
	return item.buy_price if selling else item.sell_price

## Find price this merchant sells item at. 0 if not sold here
func _selling_price(item: ItemData) -> int:
	for entry in sells:
		if entry != null and entry.item_id == item.id:
			return _price(entry, item, true)
	return 0
