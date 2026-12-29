class_name BoneShapes
extends Node

@export var area: Area3D
@export var model: Node3D
@export var bones: PackedStringArray = []
@export var tip: Vector3 = Vector3.ZERO
@export var radius: float = 0.2
@export var ground: SkeletonModifier3D
@export var active: bool = false:
	set(value):
		active = value
		if not _shapes.is_empty():
			follow()

var _skeleton: Skeleton3D
var _ids: PackedInt32Array = []
var _shapes: Array[CollisionShape3D] = []

func _ready() -> void:
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for bone in bones:
		var id := _skeleton.find_bone(bone)
		if id < 0:
			push_error("BoneShapes: no bone %s in %s" % [bone, model.name])
			return
		_ids.append(id)
	for i in _ids.size() - (1 if tip == Vector3.ZERO else 0):
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = radius
		capsule.height = radius * 2.0
		shape.shape = capsule
		shape.disabled = not active
		area.add_child(shape)
		_shapes.append(shape)

func _physics_process(_delta: float) -> void:
	if active:
		follow()

func point_of(index: int) -> Vector3:
	var last := index >= _ids.size()
	var bone := _ids[mini(index, _ids.size() - 1)]
	var point := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone) * (tip if last else Vector3.ZERO)
	return point + Vector3.UP * ground.lift_of(bone) if ground != null else point

func follow() -> void:
	for i in _shapes.size():
		var shape := _shapes[i]
		shape.set_deferred(&"disabled", not active)
		if not active:
			continue
		var from := point_of(i)
		var step := point_of(i + 1) - from
		(shape.shape as CapsuleShape3D).height = step.length() + radius * 2.0
		var turn := Basis(Quaternion(Vector3.UP, step.normalized())) if step.length() > 0.001 else Basis.IDENTITY
		shape.global_transform = Transform3D(turn, from + step / 2.0)
