class_name Enemy
extends CharacterBody3D

@onready var stats: StatsComponent = $StatsComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var state_machine: StateMachine = $StateMachine
@onready var hitbox: HitboxComponent = $HitboxComponent

@export var aggro_range: float = 8.0
@export var attack_range: float = 1.5

const LERP_VAL := 0.15

var _player: Node3D

func _ready() -> void:
	stats.died.connect(_on_died)
	hurtbox.hit_received.connect(_on_hit_received)
	
func get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
	
func distance_to_player() -> float:
	var player := get_player()
	if player == null:
		return INF
	return global_position.distance_to(player.global_position)
	
func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
		
func move_toward_point(point: Vector3, speed: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	direction = direction.normalized()
	velocity.x = lerp(velocity.x, direction.x * speed, LERP_VAL)
	velocity.z = lerp(velocity.z, direction.z * speed, LERP_VAL)
	face_toward(point)
	
func stop_moving() -> void:
	velocity.x = lerp(velocity.x, 0.0, LERP_VAL)
	velocity.z = lerp(velocity.z, 0.0, LERP_VAL)
	
func face_toward(point: Vector3) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), LERP_VAL)

func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	
func _on_died() -> void:
	state_machine.change_state(&"Dead")
