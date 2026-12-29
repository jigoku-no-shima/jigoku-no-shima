class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float)
signal parried(source_position: Vector3)
signal hit_ignored

@export var stats: StatsComponent
@export var damage_multiplier: float = 1.0

var parry_active: bool = false
var ignores_hits: bool = false
var last_hit_from: Vector3
## True when the last hit taken ignored blocking, so a guard can't hold it
var last_hit_unblockable: bool = false
## Flat damage taken off every hit, set by bosses so stronger weapons matter
var armor: float = 0.0
## Least share of a hit's damage that still gets through armor
var armor_floor: float = 0.15
var _spared_until: int = 0

func spare(seconds: float) -> void:
	_spared_until = Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)

func is_spared() -> bool:
	return Engine.get_physics_frames() < _spared_until

## unblockable skips parry and block reduction, for hits like a ground stomp
func take_hit(damage: float, source_position: Vector3, unblockable: bool = false) -> bool:
	if stats.current_health <= 0.0 or is_spared():
		return false
	last_hit_from = source_position
	last_hit_unblockable = unblockable
	if parry_active and not unblockable:
		parried.emit(source_position)
		return true
	if armor > 0.0:
		damage = maxf(damage - armor, damage * armor_floor)
	var final_damage: float = damage if unblockable else damage * damage_multiplier
	stats.take_damage(final_damage)
	hit_received.emit(final_damage)
	return false
