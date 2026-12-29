extends SkeletonModifier3D

const OUT := 0.07
const BACK := 0.95

var _axis := Vector3.RIGHT
var _angle := 0.0
var _time := 0.0
var _boss: Boss


static func on(boss: Boss, away: Vector3, degrees: float) -> SkeletonModifier3D:
	var jolt := new()
	jolt._boss = boss
	jolt._axis = Vector3.UP.cross(away).normalized()
	jolt._angle = deg_to_rad(degrees)
	boss.get_node(^"Model").find_child("Skeleton3D", true, false).add_child(jolt)
	return jolt


func tick(seconds: float) -> void:
	_time += seconds
	active = _time < OUT + BACK


func _process_modification_with_delta(_delta: float) -> void:
	var back := clampf((_time - OUT) / BACK, 0.0, 1.0)
	var share := smoothstep(0.0, OUT, _time) * exp(-3.2 * back) * cos(back * 7.0) * (1.0 - smoothstep(0.75, 1.0, back))
	var skeleton := get_skeleton()
	var foot := _boss.global_position
	var turn := Transform3D(Basis(), foot) * Transform3D(Basis(_axis, _angle * share), Vector3.ZERO) * Transform3D(Basis(), -foot)
	var local := skeleton.global_transform.affine_inverse() * turn * skeleton.global_transform
	for bone in skeleton.get_parentless_bones():
		skeleton.set_bone_global_pose(bone, local * skeleton.get_bone_global_pose(bone))
