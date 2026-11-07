## Puts an item in a hand and takes it out again
## Equip or unequip
## Items model to a hand and its modifiers

class_name EquipmentComponent
extends Node

signal equipment_changed(slot: StringName, item: EquipmentData)

## Match slot dropdown in EquipmentData
const SLOTS: Array[StringName] = [&"right_hand", &"left_hand", &"both_hands", &"head"]

## Modifiers
@export var stats: StatsComponent
@export var right_hand: Node3D
@export var left_hand: Node3D
@export var head: Node3D
## maps a slot name with what is currently in hand
var _equipped: Dictionary = {}
var _models: Dictionary = {}


func get_equipped(slot: StringName) -> EquipmentData:
	return _equipped.get(slot)

func is_equipped(item: EquipmentData) -> bool:
	return item != null and _equipped.get(item.slot) == item

## Swap item into its hand. Two-handed frees both
func equip(item: EquipmentData) -> void:
	if item == null:
		return
	if item.slot not in SLOTS:
		push_error("EquipmentComponent: %s has unknown slot %s" % [item.id, item.slot])
		return
	if item.slot == &"both_hands":
		unequip(&"right_hand")
		unequip(&"left_hand")
	elif item.slot in [&"right_hand", &"left_hand"]:
		unequip(&"both_hands")
	unequip(item.slot)
	_equipped[item.slot] = item
	for mod in item.modifiers:
		stats.add_modifier(mod)
	var hand := _hand_for(item.slot)
	if item.model != null and hand != null:
		var model := item.model.instantiate()
		hand.add_child(model)
		_models[item.slot] = model
	equipment_changed.emit(item.slot, item)

func unequip(slot: StringName) -> void:
	var item: EquipmentData = _equipped.get(slot)
	if item == null:
		return
	for mod in item.modifiers:
		stats.remove_modifier(mod)
	if _models.has(slot):
		_models[slot].queue_free()
		_models.erase(slot)
	_equipped.erase(slot)
	equipment_changed.emit(slot, null)

## Empty every hand
func unequip_all() -> void:
	for slot in _equipped.keys():
		unequip(slot)

## List items in hand, oldest first
func equipped_items() -> Array[EquipmentData]:
	var items: Array[EquipmentData] = []
	items.assign(_equipped.values())
	return items

## Equip if not equipped and unequip if it is
func toggle(item: EquipmentData) -> void:
	if is_equipped(item):
		unequip(item.slot)
	else:
		equip(item)

## Slot name to the grip node
func _hand_for(slot: StringName) -> Node3D:
	match slot:
		&"right_hand", &"both_hands":
			return right_hand
		&"left_hand":
			return left_hand
		&"head":
			return head
	return null
