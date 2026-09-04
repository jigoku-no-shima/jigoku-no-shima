class_name CharacterStats
extends Resource

@export var display_name: String = "Character"
@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var attack_power: float = 6.0
@export var move_speed: float = 6.0
@export var jump_velocity: float = 8.0

func to_dictionary() -> Dictionary:
	return {
		StatNames.MAX_HEALTH: max_health,
		StatNames.MAX_STAMINA: max_stamina,
		StatNames.ATTACK_POWER: attack_power,
		StatNames.MOVE_SPEED: move_speed,
		StatNames.JUMP_VELOCITY: jump_velocity,
	}
