extends SkeletonModifier3D

const MOVED: Array[StringName] = [&"body", &"head", &"upperarm.l", &"lowerarm.l", &"upperarm.r", &"lowerarm.r", &"upperleg.l", &"lowerleg.l", &"foot.l", &"upperleg.r", &"lowerleg.r", &"foot.r"]
const FOREARM := 1.14
const KNEE_HEIGHT := 0.11
const THIGH_BEND := 24.0
const SHIN_BEND := 86.0
const KNEEL_LEAN := 7.0

var kneel := 0.0
var bow := 0.0
var lean := 0.0
var hands := Vector3.ZERO
var gap := 0.1

var _bones: Dictionary[StringName, int] = {}
var _rests: Dictionary[StringName, Transform3D] = {}


func _find_bones() -> void:
	var skeleton := get_skeleton()
	for bone in MOVED:
		_bones[bone] = skeleton.find_bone(bone)
		_rests[bone] = skeleton.get_bone_global_rest(_bones[bone])


func _process_modification_with_delta(_delta: float) -> void:
	if _bones.is_empty():
		_find_bones()
	var skeleton := get_skeleton()
	for bone in MOVED:
		skeleton.reset_bone_pose(_bones[bone])
	var hip := _rests[&"upperleg.l"].origin.y
	var thigh := _rests[&"upperleg.l"].origin.distance_to(_rests[&"lowerleg.l"].origin)
	var shin := _rests[&"lowerleg.l"].origin.distance_to(_rests[&"foot.l"].origin)
	var bend := deg_to_rad(THIGH_BEND) * kneel
	var fold := deg_to_rad(SHIN_BEND) * kneel
	var thigh_way := Vector3(0.0, -cos(bend), sin(bend))
	var shin_way := Vector3(0.0, -cos(fold), -sin(fold))
	var foot := lerpf(_rests[&"foot.l"].origin.y, hip * KNEE_HEIGHT, kneel)
	var drop := (hip - thigh * cos(bend) - shin * cos(fold) - foot) * smoothstep(0.0, 0.2, kneel)
	var body := _rests[&"body"]
	body.basis = Basis(Vector3.RIGHT, deg_to_rad(lean + KNEEL_LEAN * kneel)) * body.basis
	body.origin.y -= drop
	skeleton.set_bone_global_pose(_bones[&"body"], body)
	var head := skeleton.get_bone_global_pose(_bones[&"head"])
	head.basis = Basis(Vector3.RIGHT, deg_to_rad(bow)) * head.basis
	skeleton.set_bone_global_pose(_bones[&"head"], head)
	for side: String in ["l", "r"]:
		_pose_leg(side, thigh_way, shin_way, thigh, shin, drop)
		_pose_arm(side)


func _pose_leg(side: String, thigh_way: Vector3, shin_way: Vector3, thigh: float, shin: float, drop: float) -> void:
	var upper := _rests["upperleg." + side]
	var lower := _rests["lowerleg." + side]
	var foot := _rests["foot." + side]
	var rest_thigh := upper.origin.direction_to(lower.origin)
	var rest_shin := lower.origin.direction_to(foot.origin)
	var turned := Quaternion(rest_shin, rest_shin.slerp(shin_way, kneel).normalized())
	var hip := upper.origin + Vector3.DOWN * drop
	var knee := hip + rest_thigh.slerp(thigh_way, kneel) * thigh
	var ankle := knee + rest_shin.slerp(shin_way, kneel) * shin
	var skeleton := get_skeleton()
	skeleton.set_bone_global_pose(_bones["upperleg." + side], Transform3D(Basis(Quaternion(rest_thigh, rest_thigh.slerp(thigh_way, kneel).normalized())) * upper.basis, hip))
	skeleton.set_bone_global_pose(_bones["lowerleg." + side], Transform3D(Basis(turned) * lower.basis, knee))
	skeleton.set_bone_global_pose(_bones["foot." + side], Transform3D(Basis(turned) * foot.basis, ankle))


func _pose_arm(side: String) -> void:
	var skeleton := get_skeleton()
	var out := 1.0 if side == "l" else -1.0
	var arm := skeleton.get_bone_global_pose(_bones["upperarm." + side]).origin
	var upper := _rests["upperarm." + side].origin.distance_to(_rests["lowerarm." + side].origin)
	var lower := upper * FOREARM
	var goal := skeleton.global_transform.affine_inverse() * hands
	goal.x += out * gap / skeleton.global_basis.get_scale().x
	var reach := goal - arm
	var length := clampf(reach.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var along := reach.normalized()
	var pole := Vector3(out * 0.75, -0.7, -0.35)
	pole = (pole - along * pole.dot(along)).normalized()
	var ahead := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var elbow := arm + along * ahead + pole * sqrt(maxf(upper * upper - ahead * ahead, 0.0))
	_point(_bones["upperarm." + side], elbow - arm)
	_point(_bones["lowerarm." + side], arm + along * length - elbow)


func _point(bone: int, way: Vector3) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
