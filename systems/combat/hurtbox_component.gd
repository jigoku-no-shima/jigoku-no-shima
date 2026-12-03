class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float)
signal parried(source_position: Vector3)

@export var stats: StatsComponent
@export var damage_multiplier: float = 1.0

var parry_active: bool = false
var last_hit_from: Vector3

## unblockable skips parry and block reduction, for hits like a ground stomp
func take_hit(damage: float, source_position: Vector3, unblockable: bool = false) -> bool:
	if stats.current_health <= 0.0:
		return false
	last_hit_from = source_position
	if parry_active and not unblockable:
		parried.emit(source_position)
		return true
	var final_damage: float = damage if unblockable else damage * damage_multiplier
	stats.take_damage(final_damage)
	hit_received.emit(final_damage)
	return false
