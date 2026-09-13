class_name Player
extends CharacterBody3D

@onready var armature: Node3D = $Armature
@onready var spring_arm_pivot: Node3D = $SpringArmPivot
@onready var spring_arm:  SpringArm3D = $SpringArmPivot/SpringArm3D
@onready var camera: Camera3D = $SpringArmPivot/SpringArm3D/Camera3D
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var stats: StatsComponent = $StatsComponent
@onready var hitbox: HitboxComponent = $Armature/HitboxComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var state_machine: StateMachine = $StateMachine

@export var walk_speed: float = 3.0
@export var run_speed: float = 6.5
@export var jump_velocity: float = 4.5
@export var death_linger: float = 2.0
@export var respawn_point: Node3D
@export var attack_stamina_cost: float = 10.0
@export var run_stamina_per_second: float = 20.0
@export var run_min_stamina: float = 20.0

const LERP_VAL := 0.15
const MOUSE_SENSITIVITY := 0.005

var _spawn_position: Vector3
var is_talking: bool = false

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_spawn_position = global_position
	hurtbox.hit_received.connect(_on_hit_received)
	stats.died.connect(_on_died)

func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("quit"):
		get_tree().quit()

	if is_talking:
		return

	if event is InputEventMouseMotion:
		spring_arm_pivot.rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		spring_arm.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -PI/4, PI/4)

func enter_dialogue() -> void:
	is_talking = true
	state_machine.change_state(&"Talk")

func exit_dialogue() -> void:
	is_talking = false
	camera.current = true
	state_machine.change_state(&"Idle")

func get_move_direction() -> Vector3:
	var input_dir := Input.get_vector("left", "right", "forward", "back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	return direction.rotated(Vector3.UP, spring_arm_pivot.rotation.y)

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

func apply_movement(direction: Vector3, move_speed: float) -> void:
	if direction:
		velocity.x = lerp(velocity.x, direction.x * move_speed, LERP_VAL)
		velocity.z = lerp(velocity.z, direction.z * move_speed, LERP_VAL)
		armature.rotation.y = lerp_angle(armature.rotation.y, atan2(-velocity.x, -velocity.z), LERP_VAL)
	else:
		velocity.x = lerp(velocity.x, 0.0, LERP_VAL)
		velocity.z = lerp(velocity.z, 0.0, LERP_VAL)

func update_run_blend() -> void:
	anim_tree.set("parameters/BlendSpace1D/blend_position", velocity.length() / run_speed)

func respawn() -> void:
	velocity = Vector3.ZERO
	global_position = respawn_point.global_position if respawn_point != null else _spawn_position
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	stats.restore_stamina(stats.get_stat(StatNames.MAX_STAMINA))
	print("%s respawned" % name)

func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])

func _on_died() -> void:
	state_machine.change_state(&"Dead")
