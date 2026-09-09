class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float)

@export var stats: StatsComponent

func take_hit(damage: float) -> void:
	if stats.current_health <= 0.0:
		return
	stats.take_damage(damage)
	hit_received.emit(damage)
