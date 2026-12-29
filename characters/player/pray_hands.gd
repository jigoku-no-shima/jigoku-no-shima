## Lays his palms together, fingers up, whenever a prayer brings his hands close
extends SkeletonModifier3D

const FAR := 0.3
const NEAR := 0.2
const PALM := 0.013
const AHEAD := 0.035
const UPWARD := Vector3(0.0, 0.94, 0.34)
const FOLLOW := 12.0

var wanted := false


func _ready() -> void:
	influence = 0.0
	active = false


func _process(delta: float) -> void:
	influence = lerpf(influence, 1.0 if wanted else 0.0, 1.0 - exp(-FOLLOW * delta))
	active = influence > 0.01


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var body := skeleton.get_bone_global_pose(skeleton.find_bone("body")).basis.orthonormalized()
	var wrists := {}
	for side: String in ["l", "r"]:
		wrists[side] = skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
	var middle: Vector3 = (wrists["l"] + wrists["r"]) * 0.5 + body.z * AHEAD
	var close := 1.0 - smoothstep(NEAR, FAR, (wrists["l"] as Vector3).distance_to(wrists["r"]))
	if close <= 0.0:
		return
	for side: String in ["l", "r"]:
		var out := body.x * (1.0 if side == "l" else -1.0)
		_reach(skeleton, side, (wrists[side] as Vector3).lerp(middle + out * PALM, close))
		var hand := skeleton.find_bone("hand." + side)
		var pose := skeleton.get_bone_global_pose(hand)
		var up := (body * UPWARD).normalized()
		var back := out * (1.0 if side == "r" else -1.0)
		pose.basis = pose.basis.orthonormalized().slerp(Basis(back, up, back.cross(up)), close)
		skeleton.set_bone_global_pose(hand, pose)


func _reach(skeleton: Skeleton3D, side: String, goal: Vector3) -> void:
	var upper := skeleton.find_bone("upperarm." + side)
	var lower := skeleton.find_bone("lowerarm." + side)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var way := shoulder.direction_to(goal)
	var far := clampf(shoulder.distance_to(goal), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var bent := shoulder + way * along + (elbow - shoulder).slide(way).normalized() * sqrt(maxf(0.0, a * a - along * along))
	_turn(skeleton, upper, elbow - shoulder, bent - shoulder)
	elbow = skeleton.get_bone_global_pose(lower).origin
	wrist = skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
	_turn(skeleton, lower, wrist - elbow, goal - elbow)


func _turn(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
