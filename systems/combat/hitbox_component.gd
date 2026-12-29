class_name HitboxComponent
extends Area3D

signal hit_landed(direction: Vector3, killed: bool)
signal hit_parried(by: HurtboxComponent)
signal hit_withheld

@export var stats: StatsComponent
## Damage per hit. Below 0 uses the owner's attack power, so attacks can each hit for their own amount
@export var damage_override: float = -1.0

## Hits ignore blocking and can't be parried, for heavy attacks
var unblockable: bool = false

var last_hit: HurtboxComponent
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
		if area.stats == stats or area.stats.current_health <= 0.0:
			return
		_targets_hit.append(area)
		var enemy := area.owner as Enemy
		if owner is Player and enemy != null and enemy.player_calms_enemies():
			hit_withheld.emit()
			return
		if area.ignores_hits:
			area.hit_ignored.emit()
			return
		if area.is_spared():
			return
		var damage := damage_override if damage_override >= 0.0 else stats.get_stat(StatNames.ATTACK_POWER)
		var was_parried: bool = area.take_hit(damage, global_position, unblockable)
		if was_parried:
			hit_parried.emit(area)
			return
		last_hit = area
		var direction: Vector3 = area.global_position - global_position
		direction.y = 0.0
		var killed: bool = area.stats.current_health <= 0.0
		hit_landed.emit(direction.normalized(), killed)
