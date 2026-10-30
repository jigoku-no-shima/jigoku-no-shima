class_name HitboxComponent
extends Area3D

signal hit_landed(direction: Vector3, killed: bool)
signal hit_parried(by: HurtboxComponent)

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
	
func strike(area: HurtboxComponent) -> void:
	_on_area_entered(area)
	
func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent and area not in _targets_hit:
		if area.stats == stats:
			return
		_targets_hit.append(area)
		var was_parried: bool = area.take_hit(stats.get_stat(StatNames.ATTACK_POWER), global_position)
		if was_parried:
			hit_parried.emit(area)
			return
		var direction: Vector3 = area.global_position - global_position
		direction.y = 0.0
		var killed: bool = area.stats.current_health <= 0.0
		hit_landed.emit(direction.normalized(), killed)
