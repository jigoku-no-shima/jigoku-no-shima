## How the cat takes a stroke: it leans into the hand, shuts its eyes and curls its tail
extends SkeletonModifier3D

const EASE := 6.0
const LEAN := 0.16
const TILT := 0.3
const CHIN_UP := 0.16
const EARS_BACK := 0.55
const SHUT := Quaternion(0.0, 0.19, 0.982, 0.0)
const TAIL: Array[String] = ["tail2", "tail3", "tail4", "tail5"]
const TAIL_SWAY := 0.2
const TAIL_PACE := 3.4
## Where a hand glides over the fur of its left side, from the crown to the shoulder: bone, spot, way out of the fur
const FUR: Array[Array] = [
	["head", Vector3(0.0083, 0.1438, -0.0153), Vector3(-0.008, 0.901, -0.433)],
	["head", Vector3(0.0208, 0.0963, -0.0648), Vector3(0.001, 0.264, -0.965)],
	["chest", Vector3(0.0246, 0.0638, -0.0544), Vector3(0.491, -0.026, -0.871)],
	["spine", Vector3(0.0591, 0.0785, -0.057), Vector3(0.69, 0.099, -0.717)],
]
const CHEEK: Array[Array] = [
	["head", Vector3(0.1091, 0.0874, 0.04), Vector3(0.934, 0.208, 0.292)],
	["head", Vector3(0.1131, 0.0834, 0.0023), Vector3(0.95, 0.27, -0.12)],
	["head", Vector3(0.0995, 0.0803, -0.0321), Vector3(0.8, 0.26, -0.54)],
]

var petted := false
var side := 1.0
## Share of the way that is left out at the crown
var skipped := 0.0
var in_front := false

var _share := 0.0
var _time := 0.0
var _poses: Dictionary[String, Transform3D] = {}


## Spot and way out of the fur in the world, along from 0 at the crown to 1 at the shoulder
func fur_at(along: float) -> Array[Vector3]:
	var place := lerpf(skipped, 1.0, clampf(along, 0.0, 1.0)) * (_way().size() - 1)
	var first := mini(int(place), _way().size() - 2)
	var a := _fur(first)
	var b := _fur(first + 1)
	var share := place - first
	return [a[0].lerp(b[0], share), a[1].slerp(b[1], share).normalized()]


func _way() -> Array[Array]:
	return CHEEK if in_front else FUR


func _fur(index: int) -> Array[Vector3]:
	var mirror := Vector3(side, 1.0, 1.0)
	var skeleton := get_skeleton()
	var bone: String = _way()[index][0]
	var pose: Transform3D = _poses.get(bone, skeleton.get_bone_global_pose(skeleton.find_bone(bone)))
	var place := skeleton.global_transform * pose
	return [place * (_way()[index][1] * mirror), (place.basis * (_way()[index][2] * mirror)).normalized()]


func _process_modification_with_delta(delta: float) -> void:
	_share = lerpf(_share, 1.0 if petted else 0.0, 1.0 - exp(-EASE * delta))
	_time += delta
	var skeleton := get_skeleton()
	if _share > 0.005:
		_enjoy(skeleton)
	for bone: String in ["head", "chest", "spine"]:
		_poses[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone))


func _enjoy(skeleton: Skeleton3D) -> void:
	_turn(skeleton, "spine", Vector3(0.0, 0.0, -side * LEAN))
	_turn(skeleton, "head", Vector3(-CHIN_UP, 0.0, -side * TILT))
	for lid: String in ["lid_l", "lid_r"]:
		var bone := skeleton.find_bone(lid)
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(SHUT, _share))
	for ear: String in ["ear_l", "ear_r"]:
		_turn(skeleton, ear, Vector3(-EARS_BACK, 0.0, 0.0))
	for i in TAIL.size():
		_turn(skeleton, TAIL[i], Vector3(0.0, 0.0, sin(_time * TAIL_PACE - i * 0.8) * TAIL_SWAY))


func _turn(skeleton: Skeleton3D, bone_name: String, by: Vector3) -> void:
	var bone := skeleton.find_bone(bone_name)
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion.from_euler(by * _share))
