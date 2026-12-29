## The hero bends over an animal and strokes it. The arm is solved each frame, so the palm lies on the fur
extends "res://levels/map/secrets/clip_pose.gd"

const Fur := preload("res://characters/animals/cat_petted.gd")
const PALM := Vector3(-0.022, 0.2, 0.0)
const WRIST := 0.1572
const HEEL := 0.043
const FLESH := 0.022
const ELBOW_OUT := Vector3(-0.6, -0.8, 0.0)
const LEAST_LEAN := deg_to_rad(16.0)
const MOST_LEAN := deg_to_rad(48.0)
const KNEES := deg_to_rad(24.0)
const HIPS_ON := 0.12
const TWIST := 0.35
const STEPS := 16
const REACH := 0.97
const LIFT := 0.07
const COMES_FROM := Vector2(0.17, 0.12)
const REACHED := 0.42
const BENDS := 0.16
const STROKES: Array[Vector2] = [Vector2(0.56, 1.06), Vector2(1.2, 1.78)]
const LEAVES := 1.84
const LENGTH := 2.35

var fur: Fur
var smile := 0.0

var _lean := LEAST_LEAN
var _effort := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var share := smoothstep(BENDS, REACHED, time) * (1.0 - smoothstep(LEAVES + 0.1, LENGTH - 0.03, time)) * influence
	smile = smoothstep(0.55, 0.8, time) * (1.0 - smoothstep(LEAVES, LENGTH - 0.15, time)) * influence
	if share <= 0.0 or not is_instance_valid(fur):
		return
	var skeleton := get_skeleton()
	var inside := skeleton.global_transform.affine_inverse()
	var spot := fur.fur_at(_along())
	var out := (inside.basis * spot[1]).normalized()
	var touch := inside * spot[0] + out * LIFT * _above() + Vector3(0.0, COMES_FROM.x, -COMES_FROM.y) * _away()
	var way := (touch - skeleton.get_bone_global_pose(skeleton.find_bone("upperarm.r")).origin).slide(out).normalized()
	var wrist := touch + out * FLESH - way * HEEL
	_bend(skeleton, wrist, share, delta)
	_reach(skeleton, wrist, out, way, share)
	_rest_left(skeleton, share)


func _along() -> float:
	if time < STROKES[0].y:
		return smoothstep(STROKES[0].x, STROKES[0].y, time)
	if time < STROKES[1].x:
		return 1.0 - smoothstep(STROKES[0].y, STROKES[1].x, time)
	return smoothstep(STROKES[1].x, STROKES[1].y, time)


func _above() -> float:
	if time > STROKES[0].y and time < STROKES[1].x:
		return sin(inverse_lerp(STROKES[0].y, STROKES[1].x, time) * PI)
	return 0.0


func _away() -> float:
	return 1.0 - smoothstep(REACHED - 0.08, STROKES[0].x, time) if time < STROKES[0].x else smoothstep(LEAVES - 0.04, LEAVES + 0.16, time)


## Leans just as far as the arm needs to get there
func _bend(skeleton: Skeleton3D, touch: Vector3, share: float, delta: float) -> void:
	var body := skeleton.find_bone("body")
	var pose := skeleton.get_bone_global_pose(body)
	var hip := skeleton.get_bone_global_pose(skeleton.find_bone("upperleg.l")).origin
	var knee := skeleton.get_bone_global_pose(skeleton.find_bone("lowerleg.l")).origin
	var foot := skeleton.get_bone_global_pose(skeleton.find_bone("foot.l")).origin
	var drop := (hip.distance_to(knee) + knee.distance_to(foot)) * (1.0 - cos(KNEES))
	var hips := pose.origin + Vector3.DOWN * drop
	var arm := skeleton.find_bone("upperarm.r")
	var shoulder := (skeleton.get_bone_global_pose(arm).origin - pose.origin).rotated(Vector3.UP, TWIST)
	var length := (skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm.r")).origin - skeleton.get_bone_global_pose(arm).origin).length() + WRIST
	var wanted := 0.0
	var least := INF
	for i in STEPS:
		var lean := float(i) / (STEPS - 1)
		var far := maxf((hips + Vector3.BACK * HIPS_ON * lean + shoulder.rotated(Vector3.RIGHT, lerpf(LEAST_LEAN, MOST_LEAN, lean))).distance_to(touch), length * REACH)
		if far < least:
			least = far
			wanted = lean
	_effort = lerpf(_effort, wanted, 1.0 - exp(-26.0 * delta)) if time > REACHED - 0.1 else 0.0
	_lean = lerpf(LEAST_LEAN, MOST_LEAN, _effort)
	hips += Vector3.BACK * HIPS_ON * _effort
	var feet: Array[Transform3D] = []
	for side: String in ["l", "r"]:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone("foot." + side)))
	pose.origin = pose.origin.lerp(hips, share)
	pose.basis = Basis(Vector3.RIGHT, _lean * share) * Basis(Vector3.UP, TWIST * share) * pose.basis
	skeleton.set_bone_global_pose(body, pose)
	for i in 2:
		_stand(skeleton, ["l", "r"][i], feet[i])
	var head := skeleton.find_bone("head")
	var face := skeleton.get_bone_global_pose(head)
	face.basis = Basis(Vector3.BACK, 0.12 * share) * Basis(Vector3.UP, -TWIST * share) * Basis(Vector3.RIGHT, -_lean * 0.45 * share) * face.basis
	skeleton.set_bone_global_pose(head, face)


func _stand(skeleton: Skeleton3D, side: String, foot: Transform3D) -> void:
	var upper := skeleton.find_bone("upperleg." + side)
	var lower := skeleton.find_bone("lowerleg." + side)
	var end := skeleton.find_bone("foot." + side)
	var hip := skeleton.get_bone_global_pose(upper).origin
	var thigh := hip.distance_to(skeleton.get_bone_global_pose(lower).origin)
	var shin := skeleton.get_bone_global_pose(lower).origin.distance_to(skeleton.get_bone_global_pose(end).origin)
	var knee := _joint(hip, foot.origin, thigh, shin, Vector3.BACK)
	_point(skeleton, upper, knee - hip)
	_point(skeleton, lower, foot.origin - skeleton.get_bone_global_pose(lower).origin)
	foot.origin = skeleton.get_bone_global_pose(end).origin
	skeleton.set_bone_global_pose(end, foot)


func _joint(from: Vector3, to: Vector3, first: float, second: float, bend: Vector3) -> Vector3:
	var gap := clampf(from.distance_to(to), absf(first - second) + 0.002, first + second - 0.002)
	var toward := from.direction_to(to)
	var along := (first * first - second * second + gap * gap) / (2.0 * gap)
	return from + toward * along + bend.slide(toward).normalized() * sqrt(maxf(first * first - along * along, 0.0))


func _point(skeleton: Skeleton3D, bone: int, way: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _reach(skeleton: Skeleton3D, wrist: Vector3, out: Vector3, way: Vector3, share: float) -> void:
	var upper := skeleton.find_bone("upperarm.r")
	var lower := skeleton.find_bone("lowerarm.r")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var upper_length := shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin)
	var elbow := _joint(shoulder, wrist, upper_length, WRIST, ELBOW_OUT)
	var raised := skeleton.get_bone_global_pose(upper)
	raised.basis = raised.basis.orthonormalized().slerp((Basis(Quaternion(raised.basis.y.normalized(), shoulder.direction_to(elbow))) * raised.basis).orthonormalized(), share)
	skeleton.set_bone_global_pose(upper, raised)
	var fore := skeleton.get_bone_global_pose(lower)
	fore.basis = fore.basis.orthonormalized().slerp(_turned(out, elbow.direction_to(wrist)), share)
	skeleton.set_bone_global_pose(lower, fore)
	var bone := skeleton.find_bone("hand.r")
	var hand := skeleton.get_bone_global_pose(bone)
	hand.basis = hand.basis.orthonormalized().slerp(_turned(out, way), share)
	skeleton.set_bone_global_pose(bone, hand)


func _turned(inner: Vector3, along: Vector3) -> Basis:
	var across := inner.slide(along)
	across = (across if across.length() > 0.05 else Vector3.UP.slide(along)).normalized()
	return Basis(across, along, across.cross(along))


func _rest_left(skeleton: Skeleton3D, share: float) -> void:
	var upper := skeleton.find_bone("upperarm.l")
	var lower := skeleton.find_bone("lowerarm.l")
	var knee := skeleton.get_bone_global_pose(skeleton.find_bone("lowerleg.l")).origin
	var hip := skeleton.get_bone_global_pose(skeleton.find_bone("upperleg.l")).origin
	var touch := hip.lerp(knee, 0.75) + Vector3(0.03, 0.05, 0.05)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := _joint(shoulder, touch, shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin), PALM.length(), Vector3(1.0, 0.0, -0.4))
	for step: Array in [[upper, elbow - shoulder], [lower, touch - elbow]]:
		var pose := skeleton.get_bone_global_pose(step[0])
		var way := (step[1] as Vector3).normalized()
		pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(pose.basis.y.normalized(), way), share)) * pose.basis
		skeleton.set_bone_global_pose(step[0], pose)
