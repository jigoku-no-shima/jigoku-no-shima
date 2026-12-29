class_name CarryItem
extends RigidBody3D

signal picked_up(holder: Node3D)
signal dropped
signal delivered(receiver: Node3D)

const GROUP := &"carry_item"
const WORLD := 1
const OUT_OF_SIGHT := 25.0

@export var item_id: StringName = &"temp_cube"
@export var drop_push: float = 1.0

var is_held: bool = false
## Set down before whoever gets it, so it lies there until the player has gone
var stays: bool = false
var display_name: String:
	get:
		if not Items.exists(item_id):
			return String(item_id)
		return Items.get_item(item_id).display_name

var _world_layer: int
var _world_mask: int
var _home: Transform3D

func _ready() -> void:
	add_to_group(GROUP)
	_world_layer = collision_layer
	_world_mask = collision_mask
	_home = global_transform
	set_process(false)
	if not Items.exists(item_id):
		push_error("CarryItem: unknown item_id %s on %s" % [item_id, name])

## in_place leaves it where it is, for hands that lift it from there
func pick_up(holder: Node3D, hold_point: Node3D, in_place := false) -> void:
	if is_held:
		return
	is_held = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	
	collision_layer = 0
	collision_mask = 0
	reparent(hold_point, in_place)
	if not in_place:
		transform = Transform3D.IDENTITY
	picked_up.emit(holder)

func drop(world_parent: Node, carry_velocity: Vector3 = Vector3.ZERO, push := drop_push) -> void:
	if not is_held:
		return
	var forward := -global_basis.z
	forward.y = 0.0
	reparent(world_parent, true)
	is_held = false
	collision_layer = _world_layer
	collision_mask = _world_mask
	freeze = false
	linear_velocity = carry_velocity + forward.normalized() * push
	dropped.emit()

func return_home() -> void:
	if is_held:
		return
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _home

func is_interactable() -> bool:
	return not stays

func consume(receiver: Node3D) -> void:
	is_held = false
	delivered.emit(receiver)
	if not stays:
		queue_free()
		return
	remove_from_group(GROUP)
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	collision_layer = WORLD
	set_process(true)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.global_position.distance_to(global_position) > OUT_OF_SIGHT:
		queue_free()
