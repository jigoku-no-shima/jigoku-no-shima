## The hero while the game is paused for Cedar's scene: he breathes, looks up at a place and starts back a little
extends SkeletonModifier3D

const BREATH := 3.1
const RISES := 0.007
const LEANS := deg_to_rad(1.3)
const FLINCH := deg_to_rad(7.0)
const CALMS := 2.6
const YAW_MOST := deg_to_rad(45.0)
const UP_MOST := deg_to_rad(38.0)
const FOLLOWS := 5.0

var goal := Vector3.INF
## 0 looks straight ahead, 1 looks at the goal
var share := 0.0

var _time := 0.0
var _start := 0.0
var _turn := Vector2.ZERO


func start_back() -> void:
	_start = 1.0


func _process_modification_with_delta(delta: float) -> void:
	_time += delta
	_start = move_toward(_start, 0.0, delta * CALMS * maxf(_start, 0.05))
	var skeleton := get_skeleton()
	var breath := 0.5 - 0.5 * cos(_time * TAU / BREATH)
	var body := skeleton.find_bone("body")
	var legs: Array[int] = [skeleton.find_bone("upperleg.l"), skeleton.find_bone("upperleg.r")]
	var stood: Array[Transform3D] = [skeleton.get_bone_global_pose(legs[0]), skeleton.get_bone_global_pose(legs[1])]
	var chest := skeleton.get_bone_global_pose(body)
	chest.basis = Basis(Vector3.LEFT, LEANS * breath + FLINCH * _start) * chest.basis
	skeleton.set_bone_global_pose(body, chest)
	for i in legs.size():
		skeleton.set_bone_global_pose(legs[i], stood[i])
	for bone: String in ["upperarm.l", "upperarm.r", "head"]:
		var which := skeleton.find_bone(bone)
		var pose := skeleton.get_bone_global_pose(which)
		pose.origin.y += RISES * breath
		skeleton.set_bone_global_pose(which, pose)
	_look(skeleton, delta)


func _look(skeleton: Skeleton3D, delta: float) -> void:
	var head := skeleton.find_bone("head")
	var pose := skeleton.get_bone_global_pose(head)
	var wanted := Vector2.ZERO
	if goal != Vector3.INF:
		var way := skeleton.global_transform.affine_inverse() * goal - pose.origin
		wanted = Vector2(clampf(atan2(way.x, way.z), -YAW_MOST, YAW_MOST), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -UP_MOST, UP_MOST)) * share
	_turn = _turn.lerp(wanted, 1.0 - exp(-FOLLOWS * delta))
	pose.basis = Basis(Vector3.UP, _turn.x) * Basis(Vector3.LEFT, _turn.y) * pose.basis
	skeleton.set_bone_global_pose(head, pose)
