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
@export var both_hands: Node3D
@export var swing_grip: Node3D
@export var grip_blend_time: float = 0.1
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
var _carry_grip: Transform3D
var _grip_tween: Tween


func _ready() -> void:
	if both_hands != null:
		_carry_grip = both_hands.transform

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
	var target: Node3D = right_hand if on else _bones_for(item.attach_point)[0]
	for part: Node3D in _models[&"both_hands"]:
		if part.get_parent() != target:
			part.reparent(target, false)

func set_swinging(on: bool) -> void:
	if both_hands == null or both_hands.get_parent() != right_hand.get_parent():
		return
	var grip: Node3D = swing_grip if swing_grip != null else right_hand
	var target: Transform3D = grip.transform if on else _carry_grip
	if _grip_tween != null:
		_grip_tween.kill()
	_grip_tween = create_tween().set_parallel(true)
	_grip_tween.tween_property(both_hands, "position", target.origin, grip_blend_time)
	_grip_tween.tween_property(both_hands, "quaternion", target.basis.get_rotation_quaternion(), grip_blend_time)
	var item: EquipmentData = _equipped.get(&"both_hands")
	if item == null or item.attach_point != &"slot" or not _models.has(&"both_hands"):
		return
	var offset: Vector3 = item.swing_offset if on else item.grip_offset
	var degrees: Vector3 = item.swing_rotation if on else item.grip_rotation
	var spin := Basis.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))).get_rotation_quaternion()
	for part: Node3D in _models[&"both_hands"]:
		_grip_tween.tween_property(part, "position", offset, grip_blend_time)
		_grip_tween.tween_property(part, "quaternion", spin, grip_blend_time)

func _attach(item: EquipmentData) -> Array[Node3D]:
	var parts: Array[Node3D] = []
	var bones := _bones_for(_attach_point_of(item))
	if item.model == null or bones.is_empty() or bones.has(null):
		return parts
	var model := item.model.instantiate() as Node3D
	if bones.size() == 1:
		bones[0].add_child(model)
		model.position = item.grip_offset
		model.rotation_degrees = item.grip_rotation
		parts.append(model)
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

func _attach_point_of(item: EquipmentData) -> StringName:
	return item.slot if item.attach_point == &"slot" else item.attach_point

func _bones_for(slot: StringName) -> Array[Node3D]:
	var bones: Array[Node3D] = []
	match slot:
		&"right_hand":
			bones.append(right_hand)
		&"both_hands":
			bones.append(both_hands if both_hands != null else right_hand)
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
