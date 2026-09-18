## What the player carries: a grid of slots each one stack of one item
extends Node

signal changed

const CAPACITY := 20

# Each entry {} or {"id": StringName, "count": int}
var _slots: Array[Dictionary] = []

func _ready() -> void:
	_reset()
	Save.register("inventory", self)

## Number of slots in the grid
func capacity() -> int:
	return CAPACITY

## Copy of one slot. {} if empty or out of range
func slot(index: int) -> Dictionary:
	if not _valid_index(index):
		return {}
	return _slots[index].duplicate()

## Copies of an item across every stack. 0 if none
func count(id: StringName) -> int:
	var total := 0
	for entry in _slots:
		if entry.get("id") == id:
			total += entry["count"]
	return total

## True if at least amount copies are held
func has(id: StringName, amount: int = 1) -> bool:
	return amount > 0 and count(id) >= amount

## True if amount copies would fit right now
func can_add(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.can_add expects a positive amount")
		return false
	var item := Items.get_item(id)
	if item == null:
		return false
	return _room_for(item) >= amount

## Fills stacks then empty slots. False and untouched if not all fit
func add(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.add expects a positive amount")
		return false
	var item := Items.get_item(id)
	if item == null or _room_for(item) < amount:
		return false
	var left := amount
	# Top up existing stacks before opening new slots
	for entry in _slots:
		if left == 0:
			break
		if entry.get("id") == id and entry["count"] < item.max_stack:
			var take: int = mini(item.max_stack - entry["count"], left)
			entry["count"] += take
			left -= take
	for i in CAPACITY:
		if left == 0:
			break
		if _slots[i].is_empty():
			var take: int = mini(item.max_stack, left)
			_slots[i] = {"id": id, "count": take}
			left -= take
	changed.emit()
	return true

## Takes from the highest stacks down. False and untouched if not enough held
func remove(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.remove expects a positive amount")
		return false
	if not Items.exists(id):
		push_error("Inventory.remove: unknown id %s" % id)
		return false
	if count(id) < amount:
		return false
	var left := amount
	for i in range(CAPACITY - 1, -1, -1):
		if left == 0:
			break
		var entry := _slots[i]
		if entry.get("id") != id:
			continue
		var take: int = mini(entry["count"], left)
		entry["count"] -= take
		left -= take
		if entry["count"] == 0:
			_slots[i] = {}
	changed.emit()
	return true

## Swaps two slots, either may be empty. False if same or out of range
func move(from: int, to: int) -> bool:
	if not _valid_index(from) or not _valid_index(to) or from == to:
		return false
	var moved := _slots[from]
	_slots[from] = _slots[to]
	_slots[to] = moved
	changed.emit()
	return true

func save_state() -> Dictionary:
	var slots := []
	for entry in _slots:
		if entry.is_empty():
			slots.append({})
		else:
			slots.append({"id": String(entry["id"]), "count": entry["count"]})
	return {"slots": slots}

## Rebuilds the grid from a save. {} empties every slot
func load_state(data: Dictionary) -> void:
	_reset()
	var saved = data.get("slots", [])
	if not (saved is Array):
		push_error("Inventory.load_state: slots is not a list")
		saved = []
	if saved.size() > CAPACITY:
		push_error("Inventory.load_state: %d saved slots, keeping the first %d" % [saved.size(), CAPACITY])
	for i in mini(saved.size(), CAPACITY):
		var entry = saved[i]
		if not (entry is Dictionary) or entry.is_empty():
			continue
		var id := StringName(str(entry.get("id", "")))
		var amount := int(entry.get("count", 0))
		if not Items.exists(id):
			push_error("Inventory.load_state: unknown item %s in slot %d, left empty" % [id, i])
			continue
		if amount < 1:
			push_error("Inventory.load_state: bad count for %s in slot %d, left empty" % [id, i])
			continue
		_slots[i] = {"id": id, "count": amount}
	changed.emit()

## Copies of item that fit in stacks with room plus empty slots
func _room_for(item: ItemData) -> int:
	var room := 0
	for entry in _slots:
		if entry.is_empty():
			room += item.max_stack
		elif entry["id"] == item.id:
			room += maxi(item.max_stack - entry["count"], 0)
	return room

## Every slot back to {}
func _reset() -> void:
	_slots.clear()
	for _i in CAPACITY:
		_slots.append({})

## Check if index is 0 to CAPACITY - 1. Errors if not
func _valid_index(index: int) -> bool:
	if index < 0 or index >= CAPACITY:
		push_error("Inventory: slot %d is outside 0..%d" % [index, CAPACITY - 1])
		return false
	return true
