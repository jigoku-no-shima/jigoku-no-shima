class_name Enemy
extends CharacterBody3D

@onready var stats: StatsComponent = $StatsComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent

func _ready() -> void:
	stats.died.connect(_on_died)
	hurtbox.hit_received.connect(_on_hit_received)
	
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	
func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	
func _on_died() -> void:
	queue_free()
