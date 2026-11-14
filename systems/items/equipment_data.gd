class_name EquipmentData
extends ItemData

@export_custom(PROPERTY_HINT_ENUM, "right_hand,left_hand,both_hands,head,chest,legs,feet,waist_right") var slot: StringName = &"right_hand"
@export_custom(PROPERTY_HINT_ENUM, "slot,right_hand,left_hand,head,waist_right,waist_left") var attach_point: StringName = &"slot"
@export var modifiers: Array[StatModifier] = []
@export var parry_window: float = 0.0
