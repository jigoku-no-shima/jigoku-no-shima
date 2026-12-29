extends SkeletonModifier3D

const NEAR := 24.0
const FAR := 30.0
const STEP_UP := 0.5
const RAY_BELOW := 0.3
const RISE_SPEED := 30.0
const FALL_RATE := 18.0

@export var first_bone: StringName = &"tongue01"
@export var bone_count: int = 12
@export var clearance: float = 0.03

var _ids: PackedInt32Array = []
var _lifts: PackedFloat32Array = []
var _ray := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	_ray.collision_mask = 1
	_ray.hit_back_faces = false
	var bone := get_skeleton().find_bone(first_bone)
	while bone >= 0 and _ids.size() < bone_count:
		_ids.append(bone)
		var children := get_skeleton().get_bone_children(bone)
		bone = children[0] if not children.is_empty() else -1
	if _ids.size() < 2:
		push_error("%s: no tongue bones from %s" % [owner.name, first_bone])
		active = false
	_lifts.resize(_ids.size() + 1)

func lift_of(bone: int) -> float:
	var at := _ids.find(bone)
	return _lifts[at] if at >= 0 else 0.0

func _process_modification_with_delta(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _ids.is_empty():
		return
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var strength := 1.0 - smoothstep(NEAR, FAR, camera.global_position.distance_to(world.origin))
	if strength <= 0.0:
		_lifts.fill(0.0)
		return
	var poses: Array[Transform3D] = []
	var points: PackedVector3Array = []
	for id in _ids:
		poses.append(skeleton.get_bone_global_pose(id))
		points.append(world * poses[-1].origin)
	points.append(world * (poses[-1] * Vector3(0.0, skeleton.get_bone_rest(_ids[-1]).origin.y, 0.0)))
	var laid := _lay(points, world.basis.z, strength, delta)
	if laid != points:
		_pose(skeleton, world, poses, points, laid)

func _lay(points: PackedVector3Array, forward: Vector3, strength: float, delta: float) -> PackedVector3Array:
	var laid := points.duplicate()
	var ground := _ground(points[0], points[0].y)
	strength *= smoothstep(-0.05, 0.05, points[0].y - ground)
	var heading := Vector2(forward.x, forward.z).normalized()
	for i in range(1, points.size()):
		var step := points[i] - points[i - 1]
		var flat := Vector2(step.x, step.z)
		var next := laid[i - 1] + step
		next.y = points[i].y
		ground = _ground(next, ground)
		var lift := maxf(ground + clearance - points[i].y, 0.0) * strength
		if delta <= 0.0:
			_lifts[i] = lift
		elif lift > _lifts[i]:
			_lifts[i] = move_toward(_lifts[i], lift, RISE_SPEED * delta)
		else:
			_lifts[i] = lerpf(lift, _lifts[i], exp(-FALL_RATE * delta))
		var long := step.length()
		var rise := clampf(points[i].y + _lifts[i] - laid[i - 1].y, -long, long)
		var reach := sqrt(long * long - rise * rise)
		flat += heading * maxf(reach - flat.length(), 0.0)
		if flat.length() > 0.0001:
			heading = flat.normalized()
		laid[i] = laid[i - 1] + Vector3(heading.x * reach, rise, heading.y * reach)
	return laid

func _ground(at: Vector3, last: float) -> float:
	_ray.from = Vector3(at.x, maxf(at.y, last) + STEP_UP, at.z)
	_ray.to = Vector3(at.x, minf(at.y, last) - RAY_BELOW, at.z)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ray)
	while not hit.is_empty() and hit.collider is CharacterBody3D:
		var skip := _ray.exclude
		skip.append(hit.rid)
		_ray.exclude = skip
		hit = space.intersect_ray(_ray)
	return (hit.position as Vector3).y if not hit.is_empty() else _ray.to.y

func _pose(skeleton: Skeleton3D, world: Transform3D, poses: Array[Transform3D], points: PackedVector3Array, laid: PackedVector3Array) -> void:
	var to_skeleton := world.affine_inverse()
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(_ids[0]))
	for i in _ids.size():
		var was := to_skeleton.basis * (points[i + 1] - points[i])
		var now := to_skeleton.basis * (laid[i + 1] - laid[i])
		var turn := Basis(Quaternion(was.normalized(), now.normalized())) if was.length() > 0.0001 and now.length() > 0.0001 else Basis.IDENTITY
		var pose := Transform3D(turn * poses[i].basis, to_skeleton * laid[i])
		skeleton.set_bone_pose(_ids[i], parent.affine_inverse() * pose)
		parent = pose
