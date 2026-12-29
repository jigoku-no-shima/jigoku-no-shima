## Puts an item in a hand and takes it out again
## Equip or unequip
## Items model to a hand and its modifiers

class_name EquipmentComponent
extends Node

signal equipment_changed(slot: StringName, item: EquipmentData)

## Match slot dropdown in EquipmentData
const SLOTS: Array[StringName] = [&"right_hand", &"left_hand", &"both_hands", &"head", &"chest", &"legs", &"feet", &"waist_right"]
const BODY_SLOTS: Array[StringName] = [&"chest", &"legs", &"feet"]

## Modifiers
@export var stats: StatsComponent
@export var right_hand: Node3D
@export var left_hand: Node3D
@export var weapon_grip: Node3D
@export var left_weapon_grip: Node3D
@export var head: Node3D
@export var body: BoneAttachment3D
@export var left_leg: BoneAttachment3D
@export var right_leg: BoneAttachment3D
@export var left_foot: BoneAttachment3D
@export var right_foot: BoneAttachment3D
@export var waist_right: Node3D
@export var waist_left: Node3D

var _equipped: Dictionary = {}
var _models: Dictionary[StringName, Array] = {}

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
	var parts := _attach(item)
	if not parts.is_empty():
		_models[item.slot] = parts
	equipment_changed.emit(item.slot, item)

func unequip(slot: StringName) -> void:
	var item: EquipmentData = _equipped.get(slot)
	if item == null:
		return
	for mod in item.modifiers:
		stats.remove_modifier(mod)
	if _models.has(slot):
		for part: Node3D in _models[slot]:
			part.queue_free()
		_models.erase(slot)
	_equipped.erase(slot)
	equipment_changed.emit(slot, null)

## Remove everything equipped
func unequip_all() -> void:
	for slot in _equipped.keys():
		unequip(slot)

## List everything equipped, oldest first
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

#katana draw as a dual handed weapon
func set_drawn(on: bool) -> void:
	var item: EquipmentData = _equipped.get(&"both_hands")
	if item == null or item.attach_point == &"slot" or not _models.has(&"both_hands"):
		return
	var target: Node3D = _hand_for(item) if on else _bones_for(item)[0]
	for part: Node3D in _models[&"both_hands"]:
		if part.get_parent() != target:
			part.reparent(target, false)

func set_hands_shown(on: bool) -> void:
	for grip: Node3D in [right_hand, left_hand, weapon_grip, left_weapon_grip, waist_left]:
		if grip != null:
			grip.visible = on

func weapon_model(left: bool = false) -> Node3D:
	for slot: StringName in [&"both_hands", &"right_hand"]:
		if _models.has(slot):
			return _models[slot][1 if left and _models[slot].size() > 1 else 0]
	return null

func _attach(item: EquipmentData) -> Array[Node3D]:
	var parts: Array[Node3D] = []
	var bones := _bones_for(item)
	if item.model == null or bones.is_empty() or bones.has(null):
		return parts
	var model := item.model.instantiate() as Node3D
	if bones.size() == 1:
		bones[0].add_child(model)
		model.position = item.grip_offset
		model.rotation_degrees = item.grip_rotation
		parts.append(model)
		if item.pair:
			var second := item.model.instantiate() as Node3D
			left_weapon_grip.add_child(second)
			parts.append(second)
	else:
		for side in bones.size():
			var piece := model.find_child("*_l" if side == 0 else "*_r", true, false) as Node3D
			if piece == null:
				push_error("EquipmentComponent: %s has no %s piece" % [item.id, "_l" if side == 0 else "_r"])
				continue
			piece.owner = null
			piece.get_parent().remove_child(piece)
			bones[side].add_child(piece)
			parts.append(piece)
		model.free()
	if item.slot in BODY_SLOTS:
		for part in parts:
			var bone := part.get_parent() as BoneAttachment3D
			part.transform = bone.get_skeleton().get_bone_global_rest(bone.bone_idx).affine_inverse()
	return parts

func _hand_for(item: EquipmentData) -> Node3D:
	return weapon_grip if weapon_grip != null and item.category == ItemData.Category.WEAPON else right_hand

func _bones_for(item: EquipmentData) -> Array[Node3D]:
	var bones: Array[Node3D] = []
	match item.slot if item.attach_point == &"slot" else item.attach_point:
		&"right_hand", &"both_hands":
			bones.append(_hand_for(item))
		&"left_hand":
			bones.append(left_hand)
		&"head":
			bones.append(head)
		&"chest":
			bones.append(body)
		&"legs":
			bones.append_array([left_leg, right_leg])
		&"feet":
			bones.append_array([left_foot, right_foot])
		&"waist_right":
			bones.append(waist_right)
		&"waist_left":
			bones.append(waist_left)
	return bones
