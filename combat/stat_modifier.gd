class_name StatModifier
extends Resource

enum ModifierType {
	FLAT,
	PERCENT,
}

@export_enum("max_health", "max_stamina", "attack_power", "move_speed", "jump_velocity")
var stat_name: String = "attack_power"

@export var type: ModifierType = ModifierType.FLAT
@export var value: float = 0.0
