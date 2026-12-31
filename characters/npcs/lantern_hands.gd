## Plays a clip, then moves the palms to a lantern that is not where the clip expects it
extends "res://levels/map/secrets/clip_pose.gd"

const SIDES: Array[String] = ["l", "r"]
const FOOT := 0.1
const ELBOW_SHARE := 0.8

## Palms in the world, left then right, and how far they go there
var goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var reach := 0.0
var lean := 0.0
var toes := 0.0
var elbows := Vector2.ZERO
## How much of reach each hand takes, left then right
var share: Array[float] = [1.0, 1.0]

var _arms: Dictionary[String, int] = {}
var _lower := 0.0


func palms() -> Array[Vector3]:
	_find_arms()
	var found: Array[Vector3] = []
	for side in SIDES:
		found.append(get_skeleton().global_transform * _palm(side))
	return found


func _find_arms() -> void:
	if not _arms.is_empty():
		return
	var skeleton := get_skeleton()
	for side in SIDES:
		for bone: String in ["upperarm.", "lowerarm."]:
			_arms[bone + side] = skeleton.find_bone(bone + side)
	_lower = clip.get_meta(&"palm")


func _palm(side: String) -> Vector3:
	var fore := get_skeleton().get_bone_global_pose(_arms["lowerarm." + side])
	return fore.origin + fore.basis.y.normalized() * _lower


func _process_modification_with_delta(delta: float) -> void:
	super(delta)
	if reach <= 0.0:
		return
	_find_arms()
	if lean != 0.0 or toes != 0.0:
		_lean_over()
	for i in SIDES.size():
		if share[i] > 0.0:
			_reach_for(SIDES[i], get_skeleton().global_transform.affine_inverse() * goals[i], reach * share[i])


func _lean_over() -> void:
	var skeleton := get_skeleton()
	var legs: Array[int] = [skeleton.find_bone("upperleg.l"), skeleton.find_bone("upperleg.r")]
	var stood: Array[Transform3D] = [skeleton.get_bone_global_pose(legs[0]), skeleton.get_bone_global_pose(legs[1])]
	var body := skeleton.find_bone("body")
	var pose := skeleton.get_bone_global_pose(body)
	var up := Vector3.UP * toes * reach
	pose.origin += up
	pose.basis = Basis(Vector3.RIGHT, lean * reach) * pose.basis
	skeleton.set_bone_global_pose(body, pose)
	for i in legs.size():
		skeleton.set_bone_global_pose(legs[i], stood[i].translated(up))
		if toes > 0.0:
			var foot := skeleton.find_bone("foot." + SIDES[i])
			var sole := skeleton.get_bone_global_pose(foot)
			sole.basis = Basis(Vector3.RIGHT, asin(toes * reach / FOOT)) * sole.basis
			skeleton.set_bone_global_pose(foot, sole)


func _reach_for(side: String, goal: Vector3, amount: float) -> void:
	var skeleton := get_skeleton()
	var arm := skeleton.get_bone_global_pose(_arms["upperarm." + side]).origin
	var elbow := skeleton.get_bone_global_pose(_arms["lowerarm." + side]).origin
	var upper := arm.distance_to(elbow)
	var way := _palm(side).lerp(goal, amount) - arm
	var length := clampf(way.length(), absf(upper - _lower) + 0.01, (upper + _lower) * 0.995)
	var along := way.normalized()
	var pole := elbow - arm
	pole = (pole - along * pole.dot(along)).normalized()
	if elbows != Vector2.ZERO:
		var turned := Vector3(elbows.x if side == "l" else -elbows.x, elbows.y, 0.0).slide(along).normalized()
		pole = pole.lerp(turned, ELBOW_SHARE * amount).slide(along).normalized()
	var ahead := (upper * upper - _lower * _lower + length * length) / (2.0 * length)
	var bend := arm + along * ahead + pole * sqrt(maxf(upper * upper - ahead * ahead, 0.0))
	_point(_arms["upperarm." + side], bend - arm)
	_point(_arms["lowerarm." + side], arm + along * length - bend)


func _point(bone: int, way: Vector3) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
