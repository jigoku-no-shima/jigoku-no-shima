extends SkeletonModifier3D

const PARTS: Dictionary[StringName, float] = {&"mixamorig_Neck": 0.4, &"mixamorig_Head": 0.6}
const MOST := deg_to_rad(34.0)
const PACE := 3.2

var target: Node3D

var _turn := 0.0

func _process_modification_with_delta(delta: float) -> void:
	var bones := get_skeleton()
	var wanted := 0.0
	if is_instance_valid(target):
		var head := bones.get_bone_global_pose(bones.find_bone(&"mixamorig_Head"))
		var toward := (bones.global_transform.affine_inverse() * target.global_position - head.origin) * Vector3(1.0, 0.0, 1.0)
		wanted = clampf(Vector3.BACK.signed_angle_to(toward, Vector3.UP), -MOST, MOST)
	_turn = lerpf(_turn, wanted, 1.0 - exp(-PACE * delta))
	if absf(_turn) < 0.002:
		return
	for part in PARTS:
		var bone := bones.find_bone(part)
		var pose := bones.get_bone_global_pose(bone)
		pose.basis = Basis(Vector3.UP, _turn * PARTS[part]) * pose.basis
		bones.set_bone_global_pose(bone, pose)
