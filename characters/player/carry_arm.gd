## Lifts the hero's right forearm while he carries something to eat or drink, so it stands upright in his hand
extends SkeletonModifier3D

const AHEAD := Vector3(-0.1, 0.12, 0.99)
const RISE := 7.0

var wanted := false
var palm_up := false

var _upper := -1
var _fore := -1


func _ready() -> void:
	var skeleton := get_skeleton()
	_upper = skeleton.find_bone("upperarm.r")
	_fore = skeleton.find_bone("lowerarm.r")
	influence = 0.0
	active = false


func _process(delta: float) -> void:
	influence = lerpf(influence, 1.0 if wanted else 0.0, 1.0 - exp(-RISE * delta))
	active = influence > 0.01


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var way := skeleton.get_bone_global_pose(skeleton.find_bone("body")).basis.orthonormalized() * AHEAD.normalized()
	var arm := skeleton.get_bone_global_pose(_upper)
	var hang := Basis(Quaternion(arm.basis.y.normalized(), Vector3(-0.22, -0.96, -0.12).normalized())) * arm.basis
	arm.basis = arm.basis.orthonormalized().slerp(hang.orthonormalized(), 0.6)
	skeleton.set_bone_global_pose(_upper, arm)
	var fore := skeleton.get_bone_global_pose(_fore)
	var back := (Vector3.DOWN if palm_up else way.cross(Vector3.UP)).slide(way).normalized()
	fore.basis = Basis(back, way, back.cross(way))
	skeleton.set_bone_global_pose(_fore, fore)
