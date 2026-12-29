## Both fists on the shaft of a heavy mallet: pulled loose from the floor, then swung onto the right shoulder.
## The mallet follows a path and the arms and legs are solved to it each frame
extends "res://characters/player/two_hands.gd"

enum { AT, SHAFT, HIPS, BODY, HEAD, POLE }

const FIST := Vector3(0.0, 0.19, 0.0)
const ON_SHAFT: Array[float] = [-0.211, -0.058]
const MIDDLE := -0.1345
const ARM := 0.366
const REACHES: Array[Vector2] = [Vector2(0.3, 0.72), Vector2(0.14, 0.56)]
const LOOSE := 3.05
const THUD := 3.42
const SHOULDERED := 4.74
const FREE := 5.3
const WHOLE := 5.65
const STANCE: Array[Vector3] = [Vector3(-0.035, 0.0, -0.12), Vector3(0.045, 0.0, 0.12)]
const STEPS_OUT: Array[Vector2] = [Vector2(0.3, 0.52), Vector2(0.04, 0.3)]
const STEPS_BACK: Array[Vector2] = [Vector2(5.22, 5.44), Vector2(4.98, 5.22)]
const STEP_HIGH := 0.045
const SHIVER := 0.0028
## Part of the turn between upper arm and fist that the forearm takes over
const FOREARM := 0.5
## Time, then turns in degrees of the left and right upper arm about itself and of the elbow about the arm.
## They keep the cape over the shoulders
const ARMS: Array[Array] = [
	[Vector3(0.4, 0.0, 0.0), Vector3(0.8, -50.0, -20.0), Vector3(2.9, -45.0, -15.0), Vector3(3.3, -40.0, 0.0), Vector3(3.9, -35.0, 0.0), Vector3(4.35, -15.0, 0.0), Vector3(4.65, 0.0, 0.0)],
	[Vector3(0.3, 0.0, 0.0), Vector3(0.8, 30.0, 0.0), Vector3(1.3, 10.0, 0.0), Vector3(1.7, 30.0, 0.0), Vector3(2.15, 20.0, 0.0), Vector3(2.55, 28.0, 0.0), Vector3(3.05, 10.0, 0.0), Vector3(3.23, -45.0, 15.0), Vector3(3.5, -32.0, 30.0), Vector3(3.95, -55.0, 28.0), Vector3(4.22, -17.0, -15.0), Vector3(4.45, -20.0, -10.0), Vector3(4.65, 0.0, 0.0)],
]

## Time, then middle between the fists, way of the shaft, hips, body and head turns in degrees (back, left, right side down), right elbow.
## Until LOOSE the first two are only added to where the mallet stands
const KEYS: Array[Array] = [
	[0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.8, -0.7, 0.2)],
	[0.55, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -0.055, -0.01), Vector3(-6.0, -4.0, 0.0), Vector3(-6.0, 0.0, 0.0), Vector3(0.9, -0.4, 0.2)],
	[0.86, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -0.075, 0.0), Vector3(-3.0, -4.0, 0.0), Vector3(-6.0, 0.0, 0.0), Vector3(0.9, -0.4, 0.2)],
	[1.2, Vector3(0.0, 0.004, 0.012), Vector3(0.0, 0.0, -0.02), Vector3(0.0, -0.09, 0.055), Vector3(16.0, -3.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[1.42, Vector3(0.0, 0.005, 0.014), Vector3(0.0, 0.0, -0.022), Vector3(0.0, -0.09, 0.06), Vector3(18.0, -3.0, 0.0), Vector3(-2.0, 0.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[1.68, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -0.08, 0.01), Vector3(0.0, -4.0, 0.0), Vector3(-8.0, 0.0, 0.0), Vector3(0.9, -0.4, 0.2)],
	[2.02, Vector3(0.006, 0.008, 0.022), Vector3(0.012, 0.0, -0.035), Vector3(0.0, -0.105, 0.08), Vector3(24.0, -5.0, 3.0), Vector3(2.0, 3.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[2.26, Vector3(-0.006, 0.01, 0.026), Vector3(-0.012, 0.0, -0.04), Vector3(0.0, -0.105, 0.085), Vector3(27.0, -1.0, -3.0), Vector3(6.0, -3.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[2.5, Vector3(0.0, 0.0, 0.004), Vector3.ZERO, Vector3(0.0, -0.115, 0.02), Vector3(-1.0, -4.0, 0.0), Vector3(-10.0, 0.0, 0.0), Vector3(0.9, -0.4, 0.2)],
	[2.8, Vector3(0.0, 0.012, 0.03), Vector3(0.0, 0.0, -0.045), Vector3(0.0, -0.105, 0.095), Vector3(30.0, -4.0, 0.0), Vector3(4.0, 0.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[LOOSE, Vector3(0.0, 0.018, 0.042), Vector3(0.0, 0.01, -0.06), Vector3(0.0, -0.095, 0.11), Vector3(36.0, -4.0, 0.0), Vector3(8.0, 0.0, 0.0), Vector3(0.8, -0.6, 0.1)],
	[3.2, Vector3(0.02, 0.665, -0.2), Vector3(0.06, -0.62, -0.78), Vector3(0.0, -0.06, 0.13), Vector3(32.0, -8.0, 0.0), Vector3(-6.0, 0.0, 0.0), Vector3(0.8, -0.6, 0.3)],
	[THUD, Vector3(0.05, 0.575, -0.272), Vector3(0.24, -0.72, -0.65), Vector3(0.01, -0.1, 0.05), Vector3(-9.0, -14.0, 3.0), Vector3(-8.0, 6.0, 0.0), Vector3(0.8, -0.6, 0.3)],
	[3.66, Vector3(0.05, 0.56, -0.272), Vector3(0.22, -0.7, -0.68), Vector3(0.005, -0.12, 0.04), Vector3(-10.0, -10.0, 3.0), Vector3(-4.0, 4.0, 0.0), Vector3(0.8, -0.6, 0.3)],
	[4.04, Vector3(0.11, 0.55, -0.25), Vector3(0.74, -0.42, -0.52), Vector3(-0.02, -0.095, 0.045), Vector3(2.0, -26.0, 0.0), Vector3(-4.0, 10.0, 0.0), Vector3(0.7, -0.6, 0.4)],
	[4.32, Vector3(0.15, 0.6, -0.235), Vector3(0.98, 0.1, -0.12), Vector3(-0.035, -0.055, 0.045), Vector3(5.0, -30.0, -4.0), Vector3(-2.0, 14.0, 0.0), Vector3(0.6, -0.7, 0.4)],
	[4.54, Vector3(0.135, 0.665, -0.2), Vector3(0.83, 0.5, 0.26), Vector3(-0.03, -0.03, 0.02), Vector3(3.0, -20.0, -5.0), Vector3(0.0, 11.0, -5.0), Vector3(0.6, -0.8, 0.5)],
	[SHOULDERED, Vector3(0.112, 0.592, -0.19), Vector3(0.63, 0.47, 0.62), Vector3(0.0, -0.075, 0.0), Vector3(-5.0, -8.0, 5.0), Vector3(-2.0, 7.0, -10.0), Vector3(0.6, -0.8, 0.5)],
	[4.96, Vector3(0.105, 0.605, -0.19), Vector3(0.62, 0.48, 0.61), Vector3(0.0, -0.06, 0.0), Vector3(-3.0, -5.0, 4.0), Vector3(-2.0, 3.5, -5.0), Vector3(0.6, -0.8, 0.5)],
	[FREE, Vector3(0.1, 0.634, -0.19), Vector3(0.62, 0.49, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.6, -0.8, 0.5)],
	[WHOLE, Vector3(0.1, 0.634, -0.19), Vector3(0.62, 0.49, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.6, -0.8, 0.5)],
]

var mallet: Node3D
## Where the mallet ends up in his hands
var grip: Node3D
var armature: Node3D
var hands: Node
## False once he lets go of it
var leads := true

var _stood: Transform3D
var _turns: Array[Quaternion] = []
var _times: Array[float] = []
var _spots: Array[Vector3] = []


func start() -> void:
	_stood = armature.global_transform.affine_inverse() * mallet.global_transform
	_turns.clear()
	_times.clear()
	_spots.clear()
	var turn := _stood.basis.get_rotation_quaternion()
	var last := _stood.basis.y.normalized()
	for key in KEYS:
		var way: Vector3 = key[1 + SHAFT]
		way = (_stood.basis.y + way if key[0] <= LOOSE else way).normalized()
		turn = Quaternion(last, way) * turn
		last = way
		_times.append(key[0])
		_spots.append(key[1 + AT] + (_stood * (Vector3.UP * MIDDLE) if key[0] <= LOOSE else Vector3.ZERO))
		_turns.append(turn.normalized())


func _process_modification_with_delta(_delta: float) -> void:
	if _turns.is_empty():
		return
	var skeleton := get_skeleton()
	var turned := skeleton.global_transform.affine_inverse() * armature.global_transform
	var held := turned.affine_inverse() * _held(skeleton)
	var settled := smoothstep(SHOULDERED + 0.05, FREE, time)
	var place := _path().interpolate_with(held, settled)
	_bend_body(skeleton, turned, place, 1.0 - settled)
	if leads:
		mallet.global_transform = armature.global_transform * place
	for i in 2:
		_hold_on(skeleton, i, turned * place, turned.basis, settled)


## The place the hold clip gives the mallet, from the bones before this pose
func _held(skeleton: Skeleton3D) -> Transform3D:
	return skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm.r")) * grip.transform


func _path() -> Transform3D:
	var i := _now()
	var at := _blend(i, _spots)
	var turn := Basis(_turn(i))
	return Transform3D(turn, at - turn.y * MIDDLE + Vector3(sin(time * 71.0), sin(time * 93.0), 0.0) * SHIVER * _strain())


func _strain() -> float:
	var most := 0.0
	for pull: Vector3 in [Vector3(1.0, 1.42, 0.35), Vector3(1.8, 2.26, 0.7), Vector3(2.6, LOOSE, 1.0)]:
		most = maxf(most, smoothstep(pull.x, pull.x + 0.2, time) * (1.0 - smoothstep(pull.y - 0.04, pull.y + 0.08, time)) * pull.z)
	return most


func _now() -> int:
	return clampi(_times.bsearch(time, false) - 1, 0, KEYS.size() - 2)


func _value(what: int) -> Vector3:
	var i := _now()
	return _blend(i, KEYS.map(func(key: Array) -> Vector3: return key[1 + what]))


func _blend(i: int, values: Array) -> Vector3:
	var before := maxi(i - 1, 0)
	var after := mini(i + 2, KEYS.size() - 1)
	var span := _times[i + 1] - _times[i]
	return (values[i] as Vector3).cubic_interpolate_in_time(values[i + 1], values[before], values[after], (time - _times[i]) / span, span, _times[before] - _times[i], _times[after] - _times[i])


func _turn(i: int) -> Quaternion:
	var before := maxi(i - 1, 0)
	var after := mini(i + 2, KEYS.size() - 1)
	var span := _times[i + 1] - _times[i]
	return _turns[i].spherical_cubic_interpolate_in_time(_turns[i + 1], _turns[before], _turns[after], (time - _times[i]) / span, span, _times[before] - _times[i], _times[after] - _times[i]).normalized()


func _bend_body(skeleton: Skeleton3D, turned: Transform3D, place: Transform3D, part: float) -> void:
	var body := skeleton.find_bone("body")
	var feet: Array[Transform3D] = []
	for i in 2:
		var foot := skeleton.get_bone_global_pose(skeleton.find_bone("foot." + SIDES[i]))
		foot.origin += turned.basis * _step(i)
		feet.append(foot)
	var pose := skeleton.get_bone_global_pose(body)
	pose.origin += turned.basis * _value(HIPS) * part
	pose.basis = _tilt(turned.basis, _value(BODY) * part) * pose.basis
	for i in 2:
		var reached := _reached(i)
		var shoulder := pose * skeleton.get_bone_pose_position(skeleton.find_bone("upperarm." + SIDES[i]))
		var gap := turned * (place * (Vector3.UP * ON_SHAFT[i])) - shoulder
		pose.origin += gap.normalized() * maxf(gap.length() - ARM, 0.0) * reached
	skeleton.set_bone_global_pose(body, pose)
	for i in 2:
		_stand(skeleton, SIDES[i], feet[i])
	var head := skeleton.find_bone("head")
	var face := skeleton.get_bone_global_pose(head)
	face.basis = _tilt(turned.basis, _value(HEAD) * part - _value(BODY) * part * 0.55) * face.basis
	skeleton.set_bone_global_pose(head, face)


func _tilt(turned: Basis, degrees: Vector3) -> Basis:
	var turn := degrees * PI / 180.0
	return turned * Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x) * Basis(Vector3.FORWARD, turn.z) * turned.inverse()


func _step(i: int) -> Vector3:
	var out := clampf(inverse_lerp(STEPS_OUT[i].x, STEPS_OUT[i].y, time), 0.0, 1.0)
	var back := clampf(inverse_lerp(STEPS_BACK[i].x, STEPS_BACK[i].y, time), 0.0, 1.0)
	return STANCE[i] * (smoothstep(0.0, 1.0, out) - smoothstep(0.0, 1.0, back)) + Vector3.UP * STEP_HIGH * (sin(out * PI) + sin(back * PI))


func _reached(i: int) -> float:
	return smoothstep(REACHES[i].x, REACHES[i].y, time)


func _hold_on(skeleton: Skeleton3D, i: int, place: Transform3D, turned: Basis, settled: float) -> void:
	var side := SIDES[i]
	var part := _reached(i)
	if part <= 0.0:
		return
	var shaft := place.basis.y.normalized()
	var fist := place * (Vector3.UP * ON_SHAFT[i])
	var upper := skeleton.find_bone("upperarm." + side)
	var lower := skeleton.find_bone("lowerarm." + side)
	var raised := skeleton.get_bone_global_pose(upper)
	var fore := skeleton.get_bone_global_pose(lower)
	var pole := _value(POLE)
	if i == 0:
		pole.x = -pole.x
	var line := raised.origin.direction_to(fist)
	var own := (fore.origin - raised.origin).slide(line).normalized()
	var bend := (turned * pole).slide(line).normalized().slerp(own, settled)
	bend = bend.rotated(line, deg_to_rad(_arm(i).z))
	var elbow := _joint(raised.origin, fist, raised.origin.distance_to(fore.origin), FIST.y, bend)
	var goal := _along_shaft(elbow.direction_to(fist), shaft)
	var hangs := Basis(Quaternion(raised.basis.y.normalized(), raised.origin.direction_to(elbow))) * raised.basis.orthonormalized()
	raised.basis = raised.basis.orthonormalized().slerp(hangs * Basis(Vector3.UP, deg_to_rad(_arm(i).y)), part)
	skeleton.set_bone_global_pose(upper, raised)
	fore = skeleton.get_bone_global_pose(lower)
	fore.basis = fore.basis.orthonormalized().slerp(goal, part)
	var straight := fore
	var carried := Basis(Quaternion(raised.basis.y.normalized(), goal.y)) * raised.basis
	var twist := wrapf(goal.z.signed_angle_to(carried.z, goal.y), -TAU * 0.75, TAU * 0.25)
	fore.basis = Basis(goal.y, twist * FOREARM * part * (1.0 - settled)) * fore.basis
	skeleton.set_bone_global_pose(lower, fore)
	var fist_pose := fore.affine_inverse() * straight * _wrist(skeleton, side, straight, shaft, part)
	var bone := skeleton.find_bone("hand." + side)
	skeleton.set_bone_pose_rotation(bone, fist_pose.basis.get_rotation_quaternion())
	skeleton.set_bone_pose_position(bone, fist_pose.origin)


func _arm(i: int) -> Vector3:
	var last := ARMS[i][0] as Vector3
	for key: Vector3 in ARMS[i]:
		if time < key.x:
			return last.lerp(key, smoothstep(last.x, key.x, time))
		last = key
	return last


func _along_shaft(way: Vector3, shaft: Vector3) -> Basis:
	var thumb := shaft.slide(way).normalized()
	return Basis(way.cross(thumb), way, thumb)


## Leans the fist about the handle in it, as Hands does for the bones without this pose
func _wrist(skeleton: Skeleton3D, side: String, fore: Transform3D, shaft: Vector3, part: float) -> Transform3D:
	var rest := skeleton.get_bone_rest(skeleton.find_bone("hand." + side))
	var hand: Object = hands._hands[side]
	var way := (fore.basis * rest.basis).orthonormalized().inverse() * shaft
	var lean := Quaternion.IDENTITY.slerp(Quaternion(Vector3.BACK, way.normalized()), part)
	return Transform3D(Basis(rest.basis.get_rotation_quaternion() * lean * hand.now[0]), rest * (hands.handle_at - lean * (hands.handle_at - (hand.now[-1] as Vector3))))
