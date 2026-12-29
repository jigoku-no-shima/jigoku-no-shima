## Raises an arm and waves it over whatever clip runs
class_name EscortWave
extends SkeletonModifier3D

const SECONDS := 1.9
const RAISE := 0.3
const LOWER := 0.4
const SWINGS := 2.6
const MOST_TWIST := deg_to_rad(80.0)

var npc: EscortNPC

var _time := SECONDS
var _side := "r"


func wave() -> void:
	_time = 0.0
	_side = "l" if npc.gestures != null and npc.gestures._held_side == "r" else "r"


func is_waving() -> bool:
	return _time < SECONDS


func _process_modification_with_delta(delta: float) -> void:
	if not is_waving():
		return
	_time += delta
	var share := smoothstep(0.0, RAISE, _time) * smoothstep(SECONDS, SECONDS - LOWER, _time)
	var out := 1.0 if _side == "l" else -1.0
	var swing := sin(_time * SWINGS * TAU)
	var skeleton := get_skeleton()
	var body := skeleton.get_bone_global_pose(skeleton.find_bone(&"body")) * skeleton.get_bone_global_rest(skeleton.find_bone(&"body")).affine_inverse()
	var turn := body.basis.orthonormalized()
	_point(skeleton.find_bone("upperarm." + _side), turn * Vector3(out, 0.75 + 0.05 * swing, 0.12), share)
	_point(skeleton.find_bone("lowerarm." + _side), turn * Vector3(out * (0.42 + 0.42 * swing), 1.0, 0.15), share)
	_show_palm(skeleton.find_bone("lowerarm." + _side), turn.z, out, share)


func _point(bone: int, way: Vector3, share: float) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(pose.basis.y.normalized(), way.normalized()), share)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _show_palm(bone: int, ahead: Vector3, out: float, share: float) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	var along := pose.basis.y.normalized()
	var twist := (pose.basis.x * out).slide(along).signed_angle_to(ahead.slide(along), along)
	pose.basis = Basis(along, clampf(twist, -MOST_TWIST, MOST_TWIST) * share) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
