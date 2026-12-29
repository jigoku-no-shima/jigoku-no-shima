extends SkeletonModifier3D

const NEAR := 32.0
const ROOT := &"hips"
const TONGUE := &"tongue"
const LOOKERS: Array[StringName] = [&"Chase", &"Alert"]
const LOOSE: Array[StringName] = [&"Chase", &"Alert", &"Idle", &"Return", &"Patrol", &"Hurt"]
const MOST_LOOK := deg_to_rad(50.0)
const LOOK_EASE := 9.0
const CALMS := 14.0
const SPRING := 13.0
const DAMPS := 0.42
const LEANS := 0.022
const MOST_LEAN := deg_to_rad(13.0)
const ROLLS := 0.045
const SWINGS := 0.085
const MOST_SWING := deg_to_rad(16.0)
const FEWEST := 0.0005

var enemy: Enemy
var _names: Dictionary[StringName, int] = {}
var _moved: PackedInt32Array = []
var _turns: Array[Quaternion] = []
var _turns_before: Array[Quaternion] = []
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
var _look := 0.0
var _speed := Vector3.ZERO
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _yaw := 0.0
var _swing := 0.0
var _swing_speed := 0.0


func _ready() -> void:
	var skeleton := get_skeleton()
	for bone in skeleton.get_bone_count():
		var title := skeleton.get_bone_name(bone)
		_names[title] = bone
		if title == ROOT or title.begins_with(TONGUE):
			_moved.append(bone)
	_turns.resize(skeleton.get_bone_count())
	_turns_before.resize(_turns.size())
	_axes.resize(_turns.size())
	_curves.resize(_turns.size())
	_places.resize(_moved.size())
	_places_before.resize(_moved.size())
	_ways.resize(_moved.size())
	_way_curves.resize(_moved.size())


func ease_from_here(seconds: float) -> void:
	_asked = seconds


func _process_modification_with_delta(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var skeleton := get_skeleton()
	if camera == null or camera.global_position.distance_to(enemy.global_position) > NEAR:
		_seen = false
		_asked = 0.0
		_long = 0.0
		return
	_ease(skeleton, delta)
	if delta > 0.0:
		_feel(delta)
	_bend(skeleton)


func _ease(skeleton: Skeleton3D, delta: float) -> void:
	if _asked > 0.0 and _seen:
		_start(skeleton)
	_asked = 0.0
	_age += delta
	if _age < _long:
		for bone in _easing:
			var turn := _at(_curves[bone], _age)
			if turn > FEWEST:
				skeleton.set_bone_pose_rotation(bone, Quaternion(_axes[bone], turn) * skeleton.get_bone_pose_rotation(bone))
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
		if angle < 0.004:
			continue
		var axis := off.get_axis().normalized()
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
	delta = minf(delta, 0.05)
	var state := enemy.state_machine.current_state
	var title := StringName(state.name) if state != null else &""
	_loose = lerpf(_loose, 1.0 if title in LOOSE else 0.0, 1.0 - exp(-CALMS * delta))
	var speed := enemy.velocity * Vector3(1.0, 0.0, 1.0)
	var push := enemy.global_basis.orthonormalized().inverse() * (speed - _speed) / delta
	_speed = speed
	push = push.limit_length(30.0)
	var spin := clampf(angle_difference(_yaw, enemy.global_rotation.y) / delta, -9.0, 9.0)
	_yaw = enemy.global_rotation.y
	var goal := Vector2(clampf(push.z * LEANS, -MOST_LEAN, MOST_LEAN), clampf(-push.x * LEANS + spin * ROLLS, -MOST_LEAN, MOST_LEAN))
	_lean_speed += ((goal - _lean) * SPRING * SPRING - _lean_speed * 2.0 * DAMPS * SPRING) * delta
	_lean += _lean_speed * delta
	_swing_speed += ((clampf(-spin * SWINGS, -MOST_SWING, MOST_SWING) - _swing) * 90.0 - _swing_speed * 5.0) * delta
	_swing += _swing_speed * delta
	var look := 0.0
	var target := enemy.get_target() if title in LOOKERS else null
	if target != null:
		var way := enemy.to_local(target.global_position)
		look = clampf(atan2(-way.x, -way.z), -MOST_LOOK, MOST_LOOK)
	_look = lerpf(_look, look, 1.0 - exp(-LOOK_EASE * delta))


func _bend(skeleton: Skeleton3D) -> void:
	if _loose < 0.01:
		return
	var lean := _lean * _loose
	if lean.length() > 0.004:
		var back := Basis(Vector3.RIGHT, -lean.x * 0.5) * Basis(Vector3.BACK, -lean.y * 0.5)
		_turn(skeleton, _names[&"spine"], back)
		_turn(skeleton, _names[&"chest"], back)
	var look := _look * _loose
	if absf(look) > 0.01 or lean.length() > 0.004:
		var level := Basis(Vector3.RIGHT, lean.x * 0.4) * Basis(Vector3.BACK, lean.y * 0.4)
		_turn(skeleton, _names[&"neck"], Basis(Vector3.UP, look * 0.4) * level)
		_turn(skeleton, _names[&"head"], Basis(Vector3.UP, look * 0.5) * level)
	var swing := _swing * _loose
	if absf(swing) > 0.01:
		for i in range(4, 13):
			var bone := _names[StringName("tongue%02d" % i)]
			var up := skeleton.get_bone_global_pose(bone).basis.orthonormalized().inverse() * Vector3.UP
			var across := skeleton.get_bone_global_pose(bone).basis.orthonormalized().inverse() * Vector3.BACK
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion((up + across).normalized(), swing * 0.5))


func _turn(skeleton: Skeleton3D, bone: int, by: Basis) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
