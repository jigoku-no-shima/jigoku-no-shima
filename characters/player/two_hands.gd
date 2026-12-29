## Lays both palms of the hero where they are told. He bends just as far as his arms need to get there
extends "res://characters/player/pet_pose.gd"

const SIDES: Array[String] = ["l", "r"]
const BISECTIONS := 9

var palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Away from what each palm touches
var outs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
## Where the fingers point, zero to follow the forearm
var fingers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var share := 0.0
## Part of share each arm follows
var arms: Array[float] = [1.0, 1.0]
var twist := 0.0
var deepest := 0.19
var steepest := deg_to_rad(62.0)
var stride := 0.0
## Where the elbows point, outward and up
var elbows := Vector2(0.6, -0.8)
## How far the farther palm stays off its place
var missed := INF

var _touch: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _process_modification_with_delta(delta: float) -> void:
	_lead(delta)
	if share <= 0.0:
		return
	var skeleton := get_skeleton()
	var inside := skeleton.global_transform.affine_inverse()
	var out: Array[Vector3] = []
	var way: Array[Vector3] = []
	for i in 2:
		_touch[i] = inside * palms[i]
		out.append((inside.basis * outs[i]).normalized())
		way.append((inside.basis * fingers[i]).normalized())
	var ends: Array[Vector3] = []
	for i in 2:
		ends.append(_touch[i] + out[i] * FLESH - way[i] * HEEL if way[i] != Vector3.ZERO else _touch[i])
	_go_down(skeleton, ends, WRIST if way[0] != Vector3.ZERO else PALM.length())
	missed = 0.0
	for i in 2:
		_lay(skeleton, SIDES[i], _touch[i], out[i], way[i], share * arms[i])
	_follow()


func _lead(_delta: float) -> void:
	pass


func _follow() -> void:
	pass


func palm(i: int) -> Vector3:
	var skeleton := get_skeleton()
	return skeleton.global_transform * _palm(skeleton, SIDES[i])


func _palm(skeleton: Skeleton3D, side: String) -> Vector3:
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side))
	return hand * Vector3(FLESH if side == "l" else -FLESH, HEEL, 0.0)


func _go_down(skeleton: Skeleton3D, ends: Array[Vector3], forearm: float) -> void:
	var body := skeleton.find_bone("body")
	var pose := skeleton.get_bone_global_pose(body)
	pose.basis = Basis(Vector3.UP, twist * share) * pose.basis
	skeleton.set_bone_global_pose(body, pose)
	var shoulders: Array[Vector3] = []
	var feet: Array[Transform3D] = []
	for side in SIDES:
		shoulders.append(skeleton.get_bone_global_pose(skeleton.find_bone("upperarm." + side)).origin - pose.origin)
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone("foot." + side)))
	var arm := (skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm.l")).origin - pose.origin - shoulders[0]).length() + forearm
	var needed := 0.0
	for i in 2:
		needed = maxf(needed, _effort_for(pose.origin, shoulders[i], ends[i], arm * REACH) * arms[i])
	var bent := needed * share
	pose.origin += _hips(needed) * share
	pose.basis = Basis(Vector3.RIGHT, steepest * bent) * pose.basis
	skeleton.set_bone_global_pose(body, pose)
	for i in 2:
		feet[i].origin.z += stride * share * (1.0 if i == 0 else -1.0)
		_stand(skeleton, SIDES[i], feet[i])
	var head := skeleton.find_bone("head")
	var face := skeleton.get_bone_global_pose(head)
	face.basis = Basis(Vector3.RIGHT, -steepest * bent * 0.4) * face.basis
	skeleton.set_bone_global_pose(head, face)


func _hips(amount: float) -> Vector3:
	return Vector3(0.0, -deepest, -deepest * 0.35) * amount


func _effort_for(hips: Vector3, shoulder: Vector3, touch: Vector3, arm: float) -> float:
	var low := 0.0
	var high := 1.0
	for step in BISECTIONS:
		var half := (low + high) * 0.5
		if (hips + _hips(half) + shoulder.rotated(Vector3.RIGHT, steepest * half)).distance_to(touch) > arm:
			low = half
		else:
			high = half
	return high


func _lay(skeleton: Skeleton3D, side: String, touch: Vector3, out: Vector3, way: Vector3, part: float) -> void:
	var hand_side := 1.0 if side == "l" else -1.0
	var upper := skeleton.find_bone("upperarm." + side)
	var lower := skeleton.find_bone("lowerarm." + side)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var upper_length := shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin)
	var bent := way != Vector3.ZERO
	var end := touch + out * FLESH - way * HEEL if bent else touch
	var elbow := _joint(shoulder, end, upper_length, WRIST if bent else PALM.length(), Vector3(elbows.x * hand_side, elbows.y, 0.0))
	var raised := skeleton.get_bone_global_pose(upper)
	raised.basis = raised.basis.orthonormalized().slerp((Basis(Quaternion(raised.basis.y.normalized(), shoulder.direction_to(elbow))) * raised.basis).orthonormalized(), part)
	skeleton.set_bone_global_pose(upper, raised)
	var line := elbow.direction_to(end)
	var inner := -out * hand_side
	var fore := skeleton.get_bone_global_pose(lower)
	fore.basis = fore.basis.orthonormalized().slerp(_turned(inner, line) * (Basis.IDENTITY if bent else Basis(Vector3.BACK, atan2(FLESH * hand_side, PALM.y))), part)
	skeleton.set_bone_global_pose(lower, fore)
	if bent:
		var bone := skeleton.find_bone("hand." + side)
		var hand := skeleton.get_bone_global_pose(bone)
		hand.basis = hand.basis.orthonormalized().slerp(_turned(inner, way), part)
		skeleton.set_bone_global_pose(bone, hand)
	if part >= share:
		missed = maxf(missed, _palm(skeleton, side).distance_to(touch))
