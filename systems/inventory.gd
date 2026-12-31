## What the player carries: a grid of stacking slots, the gear he wears, plus a pocket of mission items with no limit
extends Node

signal changed

const CAPACITY := 20
const HOTBAR_SIZE := 5
const GEAR_PLACES: Array[StringName] = [&"head", &"chest", &"left_hand", &"waist_right", &"legs", &"feet"]

# Each entry {} or {"id": StringName, "count": int}
var _slots: Array[Dictionary] = []
# Mission items by id, any count, never a slot
var _mission: Dictionary = {}
var _equipped_at: Dictionary[StringName, int] = {}
var _gear: Dictionary[StringName, StringName] = {}

func _ready() -> void:
	_reset()
	Save.register("inventory", self)

## Number of slots in the grid
func capacity() -> int:
	return CAPACITY

## Number of slots in the hotbar row, the last ones in the grid
func hotbar_size() -> int:
	return HOTBAR_SIZE

## Copy of one slot. {} if empty or out of range
func slot(index: int) -> Dictionary:
	if not _valid_index(index):
		return {}
	return _slots[index].duplicate()

## Copy of the mission pocket, id to count
func mission_items() -> Dictionary:
	return _mission.duplicate()

## Copies of an item across every stack, the pocket and worn gear. 0 if none
func count(id: StringName) -> int:
	var total: int = _mission.get(id, 0) + int(is_worn(id))
	for entry in _slots:
		if entry.get("id") == id:
			total += entry["count"]
	return total

func is_gear(item: ItemData) -> bool:
	return item is EquipmentData and (item as EquipmentData).slot in GEAR_PLACES

func gear(place: StringName) -> StringName:
	return _gear.get(place, &"")

func is_worn(id: StringName) -> bool:
	return _gear.values().has(id)

func wear(id: StringName, from: int = -1) -> bool:
	if is_worn(id):
		return true
	if from == -1:
		from = equipped_slot(id)
	if from == -1:
		from = _slots.find_custom(func(entry: Dictionary) -> bool: return entry.get("id") == id)
	if from == -1 or slot(from).get("id") != id:
		return false
	var place := (Items.get_item(id) as EquipmentData).slot
	var old := gear(place)
	_slots[from] = {} if old == &"" else {"id": old, "count": 1}
	_equipped_at.erase(id)
	_gear[place] = id
	changed.emit()
	return true

func take_off(place: StringName, to: int = -1) -> bool:
	if to == -1:
		to = _slots.find({})
	if gear(place) == &"" or to == -1 or not slot(to).is_empty():
		return false
	_slots[to] = {"id": _gear[place], "count": 1}
	_gear.erase(place)
	changed.emit()
	return true

func mark_equipped(index: int) -> void:
	if not _valid_index(index) or _slots[index].is_empty():
		return
	var id: StringName = _slots[index]["id"]
	if _equipped_at.get(id, -1) != index:
		_equipped_at[id] = index
		changed.emit()

func equipped_slot(id: StringName) -> int:
	var at: int = _equipped_at.get(id, -1)
	return at if at != -1 and _slots[at].get("id") == id else -1

## True if at least amount copies are held
func has(id: StringName, amount: int = 1) -> bool:
	return amount > 0 and count(id) >= amount

## True if amount copies would fit right now. Always for a mission item
func can_add(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.can_add expects a positive amount")
		return false
	var item := Items.get_item(id)
	if item == null:
		return false
	if _over_unique(item, amount):
		return false
	return _is_mission(item) or _room_for(item) >= amount

## Fills stacks then empty slots, or the pocket for a mission item. False and untouched if not all fit
func add(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.add expects a positive amount")
		return false
	var item := Items.get_item(id)
	if item == null or _over_unique(item, amount):
		return false
	if _is_mission(item):
		_mission[id] = _mission.get(id, 0) + amount
	elif _room_for(item) >= amount:
		_fill(item, amount)
	else:
		return false
	changed.emit()
	return true

## Takes from grid then hotbar row, last slot first, equipped copy then worn gear last, or from the pocket. False and untouched if not enough held
func remove(id: StringName, amount: int) -> bool:
	if amount < 1:
		push_error("Inventory.remove expects a positive amount")
		return false
	var item := Items.get_item(id)
	if item == null or count(id) < amount:
		return false
	if _is_mission(item):
		_mission[id] -= amount
		if _mission[id] == 0:
			_mission.erase(id)
	else:
		var left := amount
		var grid_end := CAPACITY - HOTBAR_SIZE
		# Hotbar row last, so the copy on the bar goes last
		var order := range(grid_end - 1, -1, -1) + range(CAPACITY - 1, grid_end - 1, -1)
		var worn := equipped_slot(id)
		if worn != -1:
			order.erase(worn)
			order.append(worn)
		for i in order:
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
				if i == worn:
					_equipped_at.erase(id)
		if left > 0:
			_gear.erase((item as EquipmentData).slot)
	changed.emit()
	return true

## Moves a stack, or amount of it, onto a slot: pours onto the same item, else swaps. Part of a stack never swaps. False if nothing moved
func move(from: int, to: int, amount: int = 0) -> bool:
	if not _valid_index(from) or not _valid_index(to) or from == to:
		return false
	var moved := _slots[from]
	var target := _slots[to]
	var held: int = moved.get("count", 0)
	if amount < 0 or amount > held:
		push_error("Inventory.move: slot %d holds %d, not %d" % [from, held, amount])
		return false
	if amount == 0:
		amount = held
	var same: bool = not moved.is_empty() and moved.get("id") == target.get("id")
	var room: int = (Items.get_item(moved["id"]).max_stack - target["count"]) if same else 0
	if room > 0:
		var take: int = mini(room, amount)
		target["count"] += take
		moved["count"] -= take
	elif amount < held:
		# No swapping half a stack
		if not target.is_empty():
			return false
		_slots[to] = {"id": moved["id"], "count": amount}
		moved["count"] -= amount
	else:
		_slots[from] = target
		_slots[to] = moved
		for id in _equipped_at:
			if _equipped_at[id] == from:
				_equipped_at[id] = to
			elif _equipped_at[id] == to:
				_equipped_at[id] = from
	if moved.get("count") == 0:
		_slots[from] = {}
		_follow_equipped(from, to)
	changed.emit()
	return true

## Pulls every other stack of a slot's item into it, up to max_stack. False if empty, out of range, or nothing moved
func gather(index: int) -> bool:
	if not _valid_index(index) or _slots[index].is_empty():
		return false
	var target := _slots[index]
	var limit: int = Items.get_item(target["id"]).max_stack
	var moved := 0
	for i in CAPACITY:
		if target["count"] >= limit:
			break
		var entry := _slots[i]
		if i == index or entry.get("id") != target["id"]:
			continue
		var take: int = mini(limit - target["count"], entry["count"])
		target["count"] += take
		entry["count"] -= take
		moved += take
		if entry["count"] == 0:
			_slots[i] = {}
			_follow_equipped(i, index)
	if moved == 0:
		return false
	changed.emit()
	return true

## Sends a stack from the grid to the hotbar row or back: tops up the same item, then takes the first empty slot. False if nothing moved
func quick_move(index: int) -> bool:
	if not _valid_index(index) or _slots[index].is_empty():
		return false
	var id: StringName = _slots[index]["id"]
	var limit: int = Items.get_item(id).max_stack
	var bar := CAPACITY - HOTBAR_SIZE
	var others := range(bar) if index >= bar else range(bar, CAPACITY)
	var moved := false
	for i: int in others:
		if _slots[i].get("id") == id and _slots[i]["count"] < limit:
			moved = move(index, i) or moved
			if _slots[index].is_empty():
				return true
	for i: int in others:
		if _slots[i].is_empty():
			return move(index, i)
	return moved

func _follow_equipped(from: int, to: int) -> void:
	for id in _equipped_at:
		if _equipped_at[id] == from:
			_equipped_at[id] = to

func save_state() -> Dictionary:
	var slots := []
	for entry in _slots:
		if entry.is_empty():
			slots.append({})
		else:
			slots.append({"id": String(entry["id"]), "count": entry["count"]})
	var mission := {}
	for id in _mission:
		mission[String(id)] = _mission[id]
	var equipped := {}
	for id in _equipped_at:
		if equipped_slot(id) != -1:
			equipped[String(id)] = _equipped_at[id]
	var worn := {}
	for place in _gear:
		worn[String(place)] = String(_gear[place])
	return {"slots": slots, "mission": mission, "equipped": equipped, "gear": worn}

## Rebuilds grid, worn gear and pocket from a save. {} empties all. Entries go where the current category says
func load_state(data: Dictionary) -> void:
	_reset()
	var saved = data.get("slots", [])
	if not (saved is Array):
		push_error("Inventory.load_state: slots is not a list")
		saved = []
	if saved.size() > CAPACITY:
		push_error("Inventory.load_state: %d saved slots, keeping the first %d" % [saved.size(), CAPACITY])
	var over: Array[Array] = []
	for i in mini(saved.size(), CAPACITY):
		var entry = saved[i]
		if not (entry is Dictionary) or entry.is_empty():
			continue
		var item := _saved_item(entry.get("id", ""), entry.get("count", 0), "slot %d" % i)
		if item == null:
			continue
		var amount := int(entry.get("count", 0))
		if _is_mission(item):
			_mission[item.id] = _mission.get(item.id, 0) + amount
		else:
			_slots[i] = {"id": item.id, "count": mini(amount, item.max_stack)}
			if amount > item.max_stack:
				over.append([item, amount - item.max_stack, i])
	for pair in over:
		var lost: int = pair[1] - _fill(pair[0], pair[1])
		_slots[pair[2]]["count"] += lost
	var pocket = data.get("mission", {})
	if not (pocket is Dictionary):
		push_error("Inventory.load_state: mission is not a map")
		pocket = {}
	for key in pocket:
		var item := _saved_item(key, pocket[key], "the mission pocket")
		if item == null:
			continue
		var amount := int(pocket[key])
		if _is_mission(item):
			_mission[item.id] = _mission.get(item.id, 0) + amount
		else:
			# Item left the mission category since this save. Grid takes what fits
			var lost := amount - _fill(item, amount)
			if lost > 0:
				push_error("Inventory.load_state: no room for %d %s from the mission pocket, dropped" % [lost, item.id])
	var worn = data.get("equipped", {})
	if not (worn is Dictionary):
		push_error("Inventory.load_state: equipped is not a map")
		worn = {}
	for key in worn:
		var id := StringName(str(key))
		var at = worn[key]
		if not (at is int or at is float) or at < 0 or at >= CAPACITY or _slots[int(at)].get("id") != id:
			push_error("Inventory.load_state: equipped %s at %s is not in the bag, dropped" % [id, at])
			continue
		_equipped_at[id] = int(at)
	var pieces = data.get("gear", {})
	if not (pieces is Dictionary):
		push_error("Inventory.load_state: gear is not a map")
		pieces = {}
	for key in pieces:
		var item := _saved_item(pieces[key], 1, "worn gear")
		if item == null:
			continue
		if is_gear(item) and gear((item as EquipmentData).slot) == &"":
			_gear[(item as EquipmentData).slot] = item.id
		elif _fill(item, 1) == 0:
			push_error("Inventory.load_state: no room for worn %s, dropped" % item.id)
	changed.emit()

## A unique item already held, or more than one asked for
func _over_unique(item: ItemData, amount: int) -> bool:
	return item.unique and count(item.id) + amount > 1

## True if the item goes in the pocket, not the grid
func _is_mission(item: ItemData) -> bool:
	return item.category == ItemData.Category.MISSION

## Copies of item that fit in stacks with room plus empty slots
func _room_for(item: ItemData) -> int:
	var room := 0
	for entry in _slots:
		if entry.is_empty():
			room += item.max_stack
		elif entry["id"] == item.id:
			room += maxi(item.max_stack - entry["count"], 0)
	return room

## Puts copies into stacks with room then empty slots. Returns how many were placed
func _fill(item: ItemData, amount: int) -> int:
	var left := amount
	# Top up existing stacks before opening new slots
	for entry in _slots:
		if left == 0:
			break
		if entry.get("id") == item.id and entry["count"] < item.max_stack:
			var take: int = mini(item.max_stack - entry["count"], left)
			entry["count"] += take
			left -= take
	for i in CAPACITY:
		if left == 0:
			break
		if _slots[i].is_empty():
			var take: int = mini(item.max_stack, left)
			_slots[i] = {"id": item.id, "count": take}
			left -= take
	return amount - left

## Item for one saved entry. Null and an error if the id is unknown or the count below 1
func _saved_item(raw_id, raw_count, where: String) -> ItemData:
	var id := StringName(str(raw_id))
	if not Items.exists(id):
		push_error("Inventory.load_state: unknown item %s in %s, skipped" % [id, where])
		return null
	if not (raw_count is int or raw_count is float) or int(raw_count) < 1:
		push_error("Inventory.load_state: bad count for %s in %s, skipped" % [id, where])
		return null
	return Items.get_item(id)

## Every slot back to {}, worn gear and the pocket emptied
func _reset() -> void:
	_slots.clear()
	for _i in CAPACITY:
		_slots.append({})
	_mission.clear()
	_equipped_at.clear()
	_gear.clear()

## Check if index is 0 to CAPACITY - 1. Errors if not
func _valid_index(index: int) -> bool:
	if index < 0 or index >= CAPACITY:
		push_error("Inventory: slot %d is outside 0..%d" % [index, CAPACITY - 1])
		return false
	return true
