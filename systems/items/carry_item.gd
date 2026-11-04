class_name CarryItem
extends RigidBody3D

signal picked_up(holder: Node3D)
signal dropped
signal delivered(receiver: Node3D)

@export var item_id: StringName = &"temp_cube"
@export var drop_push: float = 1.0

var is_held: bool = false
var display_name: String:
	get:
		if not Items.exists(item_id):
			return String(item_id)
		return Items.get_item(item_id).display_name

var _world_layer: int
var _world_mask: int
var _home: Transform3D

func _ready() -> void:
	add_to_group(LockOnComponent.GROUP)
	_world_layer = collision_layer
	_world_mask = collision_mask
	_home = global_transform
	if not Items.exists(item_id):
		push_error("CarryItem: unknown item_id %s on %s" % [item_id, name])

func can_be_locked_on() -> bool:
	return not is_held

func pick_up(holder: Node3D, hold_point: Node3D) -> void:
	if is_held:
		return
	is_held = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	
	collision_layer = 0
	collision_mask = 0
	reparent(hold_point, false)
	transform = Transform3D.IDENTITY
	picked_up.emit(holder)

func drop(world_parent: Node, carry_velocity: Vector3 = Vector3.ZERO) -> void:
	if not is_held:
		return
	var forward := -global_basis.z
	forward.y = 0.0
	reparent(world_parent, true)
	is_held = false
	collision_layer = _world_layer
	collision_mask = _world_mask
	freeze = false
	linear_velocity = carry_velocity + forward.normalized() * drop_push
	dropped.emit()

func return_home() -> void:
	if is_held:
		return
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _home

func consume(receiver: Node3D) -> void:
	is_held = false
	delivered.emit(receiver)
	queue_free()
