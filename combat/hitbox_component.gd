class_name HitboxComponent
extends Area3D

@export var stats: StatsComponent

var _targets_hit: Array[HurtboxComponent] = []

func _ready() -> void:
	monitoring = false
	area_entered.connect(_on_area_entered)

func activate() -> void:
	_targets_hit.clear()
	set_deferred("monitoring", true)

func deactivate() -> void:
	set_deferred("monitoring", false)
	
func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent and area not in _targets_hit:
		if area.stats == stats:
			return
		_targets_hit.append(area)
		area.take_hit(stats.get_stat(StatNames.ATTACK_POWER))
