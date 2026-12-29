## Joins his clips: each new one starts from the pose and the speed he has, then takes over.
## Between blows his tongue, hair and tub also swing after his body
extends SkeletonModifier3D

const NEAR := 40.0
const ROOTS: Array[StringName] = [&"hips", &"belly", &"tub"]
const TONGUE := "tongue"
const LOOSE: Array[StringName] = [&"Chase", &"Stunned", &"Struck"]
const LOCKS: Array[StringName] = [&"hair1", &"lock1.l", &"lock1.r"]
const FEWEST := 0.0005
const CALMS := 7.0
const SPIN_SWING := 0.07
const PUSH_SWING := 0.012
const MOST_SWING := deg_to_rad(12.0)
const TUB_SHARE := 0.35
const PULL := 70.0
const DAMP := 5.0

var boss: AkanameGiant
var _names: Dictionary[StringName, int] = {}
var _moved: PackedInt32Array = []
var _tongue: PackedInt32Array = []
var _turns: Array[Quaternion] = []
var _turns_before: Array[Quaternion] = []
var _sizes: PackedVector3Array = []
var _size_from: PackedVector3Array = []
var _places: PackedVector3Array = []
var _places_before: PackedVector3Array = []
var _axes: PackedVector3Array = []
var _curves: Array[PackedFloat32Array] = []
var _ways: PackedVector3Array = []
var _way_curves: Array[PackedFloat32Array] = []
var _easing: PackedInt32Array = []
var _asked := 0.0
var _long := 0.0
var _age := 0.0
var _step := 1.0 / 60.0
var _seen := false
var _loose := 0.0
var _speed := Vector3.ZERO
var _yaw := 0.0
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO


func _ready() -> void:
	var skeleton := get_skeleton()
	var count := skeleton.get_bone_count()
	for bone in count:
		var title := skeleton.get_bone_name(bone)
		_names[StringName(title)] = bone
		if title.begins_with(TONGUE):
			_tongue.append(bone)
		if StringName(title) in ROOTS or title.begins_with(TONGUE):
			_moved.append(bone)
	_turns.resize(count)
	_turns_before.resize(count)
	_sizes.resize(count)
	_size_from.resize(count)
	_axes.resize(count)
	_curves.resize(count)
	_places.resize(_moved.size())
	_places_before.resize(_moved.size())
	_ways.resize(_moved.size())
	_way_curves.resize(_moved.size())


func ease_from_here(seconds: float) -> void:
	_asked = seconds


func _process_modification_with_delta(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(boss.global_position) > NEAR:
		_seen = false
		_asked = 0.0
		_long = 0.0
		return
	var skeleton := get_skeleton()
	_ease(skeleton, delta)
	if delta > 0.0:
		_feel(minf(delta, 0.05))
	_hang(skeleton)


func _ease(skeleton: Skeleton3D, delta: float) -> void:
	if _asked > 0.0 and _seen:
		_start(skeleton)
	_asked = 0.0
	_age += delta
	if _age < _long:
		var left := 1.0 - smoothstep(0.0, _long, _age)
		for bone in _easing:
			var turn := _at(_curves[bone], _age)
			if turn > FEWEST:
				skeleton.set_bone_pose_rotation(bone, Quaternion(_axes[bone], turn) * skeleton.get_bone_pose_rotation(bone))
			var size := skeleton.get_bone_pose_scale(bone)
			if not size.is_equal_approx(_size_from[bone]):
				skeleton.set_bone_pose_scale(bone, size.lerp(_size_from[bone], left))
		for i in _moved.size():
			var far := _at(_way_curves[i], _age)
			if far > FEWEST:
				skeleton.set_bone_pose_position(_moved[i], skeleton.get_bone_pose_position(_moved[i]) + _ways[i] * far)
	if delta <= 0.0:
		return
	_step = delta
	for bone in _turns.size():
		_turns_before[bone] = _turns[bone]
		_turns[bone] = skeleton.get_bone_pose_rotation(bone)
		_sizes[bone] = skeleton.get_bone_pose_scale(bone)
	for i in _moved.size():
		_places_before[i] = _places[i]
		_places[i] = skeleton.get_bone_pose_position(_moved[i])
	_seen = true


func _start(skeleton: Skeleton3D) -> void:
	_long = _asked
	_age = 0.0
	_easing.clear()
	for bone in _turns.size():
		var goal := skeleton.get_bone_pose_rotation(bone).inverse()
		var off := (_turns[bone] * goal).normalized()
		if off.w < 0.0:
			off = -off
		var angle := off.get_angle()
		_size_from[bone] = _sizes[bone]
		if angle < 0.004 and _sizes[bone].is_equal_approx(skeleton.get_bone_pose_scale(bone)):
			continue
		var axis := off.get_axis().normalized() if angle > 0.0001 else Vector3.UP
		var before := _turns_before[bone] * goal
		var was := 2.0 * atan2(Vector3(before.x, before.y, before.z).dot(axis), before.w)
		_axes[bone] = axis
		_curves[bone] = _curve(angle, angle_difference(was, angle) / _step)
		_easing.append(bone)
	for i in _moved.size():
		var goal := skeleton.get_bone_pose_position(_moved[i])
		var off := _places[i] - goal
		var far := off.length()
		_ways[i] = off / far if far > FEWEST else Vector3.ZERO
		_way_curves[i] = _curve(far, (far - (_places_before[i] - goal).dot(_ways[i])) / _step)


## A curve from this far off, at this speed, to nothing, with no jolt at either end
func _curve(from: float, speed: float) -> PackedFloat32Array:
	speed = clampf(speed, -from * 24.0, 0.0)
	var long := _long
	if speed < 0.0:
		long = minf(long, -5.0 * from / speed)
	var pull := maxf((-8.0 * speed * long - 20.0 * from) / (long * long), 0.0)
	var a := -(pull * long * long + 6.0 * speed * long + 12.0 * from) / (2.0 * pow(long, 5.0))
	var b := (3.0 * pull * long * long + 16.0 * speed * long + 30.0 * from) / (2.0 * pow(long, 4.0))
	var c := -(3.0 * pull * long * long + 12.0 * speed * long + 20.0 * from) / (2.0 * pow(long, 3.0))
	return PackedFloat32Array([from, speed, pull / 2.0, c, b, a, long])


func _at(curve: PackedFloat32Array, t: float) -> float:
	if t >= curve[6]:
		return 0.0
	return curve[0] + t * (curve[1] + t * (curve[2] + t * (curve[3] + t * (curve[4] + t * curve[5]))))


func _feel(delta: float) -> void:
	_loose = lerpf(_loose, 1.0 if boss.is_alive() and boss.state_machine.current_state.name in LOOSE else 0.0, 1.0 - exp(-CALMS * delta))
	var speed := boss.velocity * Vector3(1.0, 0.0, 1.0)
	var push := (boss.global_basis.inverse() * (speed - _speed) / delta).limit_length(20.0)
	_speed = speed
	var spin := clampf(angle_difference(_yaw, boss.global_rotation.y) / delta, -6.0, 6.0)
	_yaw = boss.global_rotation.y
	var goal := Vector2(push.z * PUSH_SWING, -spin * SPIN_SWING - push.x * PUSH_SWING).clampf(-MOST_SWING, MOST_SWING)
	_swing_speed += ((goal - _swing) * PULL - _swing_speed * DAMP) * delta
	_swing += _swing_speed * delta


func _hang(skeleton: Skeleton3D) -> void:
	var swing := _swing * _loose
	if swing.length() < 0.004:
		return
	var into := skeleton.global_basis.orthonormalized().inverse() * boss.global_basis.orthonormalized()
	if not boss.broken:
		_turn(skeleton, _names[&"tub"], into * Basis(Vector3.RIGHT, swing.x * TUB_SHARE) * Basis(Vector3.BACK, swing.y * TUB_SHARE) * into.inverse())
	for lock in LOCKS:
		_turn(skeleton, _names[lock], into * Basis(Vector3.RIGHT, swing.x) * Basis(Vector3.BACK, swing.y) * into.inverse())
	if not boss.tongue.is_held():
		for i in range(4, _tongue.size()):
			_turn(skeleton, _tongue[i], into * Basis(Vector3.UP, swing.y * 0.35) * into.inverse())


func _turn(skeleton: Skeleton3D, bone: int, by: Basis) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
