extends "res://characters/player/two_hands.gd"

var bends: Array[Vector3] = [Vector3(0.6, -0.8, 0.0), Vector3(-0.6, -0.8, 0.0)]
var rolls: Array[float] = [1.0, 1.0]


func _lay(skeleton: Skeleton3D, side: String, touch: Vector3, out: Vector3, way: Vector3, part: float) -> void:
	var i := SIDES.find(side)
	var inner := out if side == "r" else -out
	var upper := skeleton.find_bone("upperarm." + side)
	var lower := skeleton.find_bone("lowerarm." + side)
	var end := skeleton.find_bone("hand." + side)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var wrist := touch + out * FLESH - way * HEEL
	var elbow := _joint(shoulder, wrist, shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin), WRIST, bends[i])
	var bend := (shoulder + wrist) * 0.5 - elbow
	var hangs := skeleton.get_bone_global_pose(upper).basis.orthonormalized()
	hangs = Basis(Quaternion(hangs.y, shoulder.direction_to(elbow))) * hangs
	var goals: Array[Basis] = [hangs.slerp(_limb(hangs.y, bend), rolls[i]), _limb(elbow.direction_to(wrist), bend), _turned(inner, way)]
	var line := goals[1].y
	var straight := Basis(Quaternion(way, line)) * goals[2]
	goals[1] = Basis(line, atan2(line.dot(goals[1].x.cross(straight.x)), goals[1].x.dot(straight.x)) * 0.5) * goals[1]
	var bones: Array[int] = [upper, lower, end]
	for k in 3:
		var pose := skeleton.get_bone_global_pose(bones[k])
		pose.basis = pose.basis.orthonormalized().slerp(goals[k], part)
		skeleton.set_bone_global_pose(bones[k], pose)
	if part >= share:
		missed = maxf(missed, _palm(skeleton, side).distance_to(touch))


func _limb(way: Vector3, bend: Vector3) -> Basis:
	var ahead := bend.slide(way).normalized()
	return Basis(way.cross(ahead), way, ahead)
