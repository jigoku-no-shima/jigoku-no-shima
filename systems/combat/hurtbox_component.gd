class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float)

@export var stats: StatsComponent
var last_hit_from: Vector3

func take_hit(damage: float, source_position: Vector3) -> void:
	if stats.current_health <= 0.0:
		return
	last_hit_from = source_position
	stats.take_damage(damage)
	hit_received.emit(damage)
