extends "res://characters/enemies/akaname/tongue_ground.gd"

const BLEND := 0.12
const THICK := 0.12
const FULL_FROM := 0.1
const THINNEST := 0.35
const Pose := preload("res://characters/enemies/akaname_giant/giant_pose.gd")

var _line: PackedVector3Array = []
var _share: float = 0.0
var _holding := false
var joints: PackedVector3Array = []
var tucked := false
@onready var _sits: Pose = $"../Pose"

func follow(line: PackedVector3Array, at_once: bool = false) -> void:
	_line = line
	_holding = true
	if at_once:
		_share = 1.0

func release() -> void:
	_holding = false

func is_held() -> bool:
	return _holding

func _process_modification_with_delta(delta: float) -> void:
	var hidden: bool = not _holding and (tucked or _sits.inside > 0.4)
	if hidden and not _ids.is_empty():
		_line = _behind_lips()
	_share = move_toward(_share, 1.0 if _holding or hidden else 0.0, delta / BLEND)
	if _sits.inside >= 1.0:
		_share = 1.0
	if _share <= 0.0 or _line.size() < 2 or _ids.is_empty():
		super(delta)
		_remember()
		return
	_lifts.fill(0.0)
	var skeleton := get_skeleton()
	var world := skeleton.global_transform
	_line[0] = world * skeleton.get_bone_global_pose(_ids[0]).origin
	var laid := _over_ground(spread(_line, _ids.size() + 1))
	if _share < 1.0:
		var clip: PackedVector3Array = []
		for id in _ids:
			clip.append(world * skeleton.get_bone_global_pose(id).origin)
		clip.append(world * (skeleton.get_bone_global_pose(_ids[-1]) * Vector3(0.0, skeleton.get_bone_rest(_ids[-1]).origin.y, 0.0)))
		for i in laid.size():
			laid[i] = clip[i].lerp(laid[i], smoothstep(0.0, 1.0, _share))
	_draw_along(skeleton, world.affine_inverse(), laid)
	_remember()

func _behind_lips() -> PackedVector3Array:
	var head: Transform3D = _sits.head_now
	var from := get_skeleton().global_transform * get_skeleton().get_bone_global_pose(_ids[0]).origin
	return [from, head * Vector3(0.0, 0.62, -0.17)]

func mouth() -> Vector3:
	return joints[0] if not joints.is_empty() else get_skeleton().global_position

func _remember() -> void:
	if _ids.is_empty():
		return
	var skeleton := get_skeleton()
	joints.clear()
	for id in _ids:
		joints.append(skeleton.global_transform * skeleton.get_bone_global_pose(id).origin)
	joints.append(skeleton.global_transform * (skeleton.get_bone_global_pose(_ids[-1]) * Vector3(0.0, skeleton.get_bone_rest(_ids[-1]).origin.y, 0.0)))

func _over_ground(points: PackedVector3Array) -> PackedVector3Array:
	var last := points[0].y
	for i in range(1, points.size()):
		last = _ground(points[i], last)
		points[i].y = maxf(points[i].y, last + THICK)
		var between := points[i - 1].lerp(points[i], 0.5)
		var short := _ground(between, last) + THICK - between.y
		if short > 0.0 and i > 1:
			points[i - 1].y += short
			points[i].y += short
	return points

func _draw_along(skeleton: Skeleton3D, to_skeleton: Transform3D, laid: PackedVector3Array) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(_ids[0]))
	var normal := to_skeleton.basis * Vector3.UP
	var last := Vector3.ZERO
	for i in _ids.size():
		var way := (to_skeleton.basis * (laid[i + 1] - laid[i])).normalized()
		if way == Vector3.ZERO:
			way = last if last != Vector3.ZERO else Vector3.BACK
		if last != Vector3.ZERO and last.angle_to(way) > 0.001:
			normal = Quaternion(last, way) * normal
		var side := way.cross(normal)
		if side.length_squared() < 0.001:
			side = way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		normal = side.cross(way)
		var size := clampf(laid[i].distance_to(laid[i + 1]) / FULL_FROM, THINNEST, 1.0)
		var pose := Transform3D(Basis(side, way, normal).scaled(Vector3.ONE * size), to_skeleton * laid[i])
		skeleton.set_bone_pose(_ids[i], parent.affine_inverse() * pose)
		parent = pose
		last = way

static func spread(line: PackedVector3Array, count: int) -> PackedVector3Array:
	var long: PackedFloat32Array = [0.0]
	for i in range(1, line.size()):
		long.append(long[-1] + line[i].distance_to(line[i - 1]))
	var found: PackedVector3Array = []
	var part := 1
	for i in count:
		var at := long[-1] * i / (count - 1)
		while part < line.size() - 1 and long[part] < at:
			part += 1
		found.append(line[part - 1].lerp(line[part], clampf(inverse_lerp(long[part - 1], long[part], at), 0.0, 1.0)) if long[part] > long[part - 1] else line[part])
	return found

static func smooth(corners: PackedVector3Array, steps: int = 6) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for i in corners.size() - 1:
		var before := corners[maxi(i - 1, 0)]
		var after := corners[mini(i + 2, corners.size() - 1)]
		for k in steps:
			found.append(corners[i].cubic_interpolate(corners[i + 1], before, after, float(k) / steps))
	found.append(corners[-1])
	return found
