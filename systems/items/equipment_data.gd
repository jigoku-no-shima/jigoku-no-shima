class_name EquipmentData
extends ItemData

@export_custom(PROPERTY_HINT_ENUM, "right_hand,left_hand,both_hands") var slot: StringName = &"right_hand"
@export var modifiers: Array[StatModifier] = []
