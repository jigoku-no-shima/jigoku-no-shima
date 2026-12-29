extends SkeletonModifier3D

const WIDEST := 1.25
const BEHIND := 2.2
const LOWEST := 0.4
const HIGHEST := 0.6
const EASE := 4.5

var at: Vector3 = Vector3.ZERO
var wanted: bool = false

var _yaw: float = 0.0
var _pitch: float = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var head := skeleton.find_bone("head")
	var pose := skeleton.get_bone_global_pose(head)
	var way := skeleton.to_local(at) - pose.origin
	var yaw := atan2(way.x, way.z)
	var seen := wanted and absf(yaw) < BEHIND
	var pitch := clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -HIGHEST, LOWEST)
	var share := 1.0 - exp(-EASE * delta)
	_yaw = lerpf(_yaw, clampf(yaw, -WIDEST, WIDEST) if seen else 0.0, share)
	_pitch = lerpf(_pitch, pitch if seen else 0.0, share)
	pose.basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0)) * pose.basis
	skeleton.set_bone_global_pose(head, pose)
