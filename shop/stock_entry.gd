## One item a merchant sells or buys
class_name StockEntry
extends Resource

@export var item_id: StringName = &""
## 0 uses item's own price
@export var price: int = 0
## How many ever traded here. 0 for no limit
@export var limit: int = 0
## Hidden until this mission is done, so new areas add new stock. Empty is always shown
@export var unlocked_by_mission: StringName = &""
