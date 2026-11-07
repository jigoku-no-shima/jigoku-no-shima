class_name EquipmentData
extends ItemData

@export_custom(PROPERTY_HINT_ENUM, "right_hand,left_hand,both_hands,head,chest,legs,feet") var slot: StringName = &"right_hand"
@export var modifiers: Array[StatModifier] = []
@export var parry_window: float = 0.0
