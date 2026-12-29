## Turning on the spot. The body turns as the fight wants, the feet stay on the ground where they are
## until they are lifted, carried round and set down again, one after the other.
## Shoulders go first, hips follow the feet, the weight goes over the foot that stands.
## It lies over any clip whose feet do not walk by themselves
extends SkeletonModifier3D

const LEGS := {
	&"hips": &"mixamorig_Hips",
	&"back": [&"mixamorig_Spine", &"mixamorig_Spine1", &"mixamorig_Spine2"],
	&"legs": [&"mixamorig_LeftUpLeg", &"mixamorig_LeftLeg", &"mixamorig_LeftFoot", &"mixamorig_RightUpLeg", &"mixamorig_RightLeg", &"mixamorig_RightFoot"],
}
const WALKS: Array[StringName] = [&"walk", &"run", &"walk3", &"run3", &"walk_drag", &"run_drag", &"attackRun", &"prowl_l", &"prowl_r", &"crawl", &"entrance", &"skid", &"leap", &"whirl"]
const LEAVES: Array[StringName] = [&"Struck", &"Dead", &"Leap", &"Whirl", &"Pounce", &"Wall"]
const LONGEST_FRAME := 0.05
const JUMP := 0.6
const FAR_JUMP := 1.0
const EASE := 12.0
const LETS_GO := 11.0
const STARTS := deg_to_rad(15.0)
const TIDIES := deg_to_rad(7.0)
const TIDY_AFTER := 0.12
const AHEAD := 0.09
const MOST_AHEAD := deg_to_rad(24.0)
const FURTHEST := deg_to_rad(62.0)
const FAST := deg_to_rad(330.0)
const SLOW_STEP := 0.36
const FAST_STEP := 0.2
const NEXT_AT := 0.6
const LIFT := 0.17
const TOE := deg_to_rad(24.0)
const HIPS := 0.7
const HIP_EASE := 14.0
const LEADS := 0.075
const MOST_LEAD := deg_to_rad(17.0)
const OVER_FOOT := 0.42
const SINKS := 0.035
const LEANS := deg_to_rad(4.0)
const HAND_LOW := 0.2
const HAND_HIGH := 0.5

signal stepped(side: int, place: Vector3)

var boss: CharacterBody3D
var pace := 1.0
var _hips := -1
var _back: Array = []
var _legs: Array = []
var _arms: Array = []
var _yaw := 0.0
var _spot := Vector3.ZERO
var _rate := 0.0
var _still := 0.0
var _lag: Array[float] = [0.0, 0.0]
var _from: Array[float] = [0.0, 0.0]
var _at: Array[float] = [-1.0, -1.0]
var _hip_lag := 0.0
var _lead := 0.0
var _aside := 0.0
var _sink := 0.0
var _fresh := true


static func on(who: CharacterBody3D, skeleton: Skeleton3D, names := LEGS, how_fast := 1.0) -> SkeletonModifier3D:
	var steps := new()
	steps.boss = who
	steps.pace = how_fast
	steps._hips = skeleton.find_bone(names[&"hips"])
	for part: Array in [[steps._back, &"back"], [steps._legs, &"legs"], [steps._arms, &"arms"]]:
		for bone: StringName in names.get(part[1], []):
			part[0].append(skeleton.find_bone(bone))
	skeleton.add_child(steps)
	skeleton.move_child(steps, 0)
	return steps


func is_turning() -> bool:
	return _at[0] >= 0.0 or _at[1] >= 0.0


func _stands() -> bool:
	return boss.state_machine.current_state != null and boss.is_alive() and boss.is_on_floor() and boss.state_machine.current_state.name not in LEAVES and boss.anim_player.current_animation not in WALKS


func _process_modification_with_delta(delta: float) -> void:
	delta = minf(delta, LONGEST_FRAME)
	if delta <= 0.0:
		return
	var here := boss.get_global_transform_interpolated()
	var yaw := here.basis.get_euler().y
	if here.origin.distance_to(_spot) > FAR_JUMP:
		_fresh = true
		_lag.fill(0.0)
		_at.fill(-1.0)
	_spot = here.origin
	var turned := 0.0 if _fresh else angle_difference(_yaw, yaw)
	_fresh = false
	_yaw = yaw
	if absf(turned) > JUMP:
		turned = 0.0
	_rate = lerpf(_rate, turned / delta, 1.0 - exp(-EASE * 2.0 * delta))
	_still = _still + delta if absf(_rate) < 0.25 else 0.0
	if _stands():
		_step(turned, delta)
	else:
		for side in 2:
			_lag[side] *= exp(-LETS_GO * delta)
			_at[side] = -1.0
	var stands := _stands()
	var mean := (_lag[0] + _lag[1]) / 2.0
	_hip_lag = lerpf(_hip_lag, mean * HIPS, 1.0 - exp(-HIP_EASE * delta))
	_lead = lerpf(_lead, clampf(_rate * LEADS, -MOST_LEAD, MOST_LEAD) if stands else 0.0, 1.0 - exp(-EASE * delta))
	var over := 0.0
	for side in 2:
		if _at[side] >= 0.0:
			over += (1.0 if side == 0 else -1.0) * sin(PI * _at[side])
	_aside = lerpf(_aside, over, 1.0 - exp(-EASE * delta))
	_sink = lerpf(_sink, clampf(absf(mean) / STARTS, 0.0, 1.0), 1.0 - exp(-EASE * delta))
	if maxf(maxf(absf(_lag[0]), absf(_lag[1])), maxf(absf(_hip_lag), maxf(absf(_lead), absf(_aside)))) > 0.002:
		_pose()


func _step(turned: float, delta: float) -> void:
	var fast := clampf(absf(_rate) / FAST, 0.0, 1.0)
	var ahead := clampf(_rate * AHEAD, -MOST_AHEAD, MOST_AHEAD)
	for side in 2:
		if _at[side] < 0.0:
			_lag[side] = clampf(_lag[side] + turned, -FURTHEST, FURTHEST)
			continue
		_from[side] += turned
		_at[side] += delta * pace / lerpf(SLOW_STEP, FAST_STEP, fast)
		if _at[side] >= 1.0:
			_at[side] = -1.0
			_lag[side] = -ahead
			stepped.emit(side, _place(side))
		else:
			_lag[side] = clampf(lerpf(_from[side], -ahead, smoothstep(0.08, 0.95, _at[side])), -FURTHEST, FURTHEST)
	var other := maxf(_at[0], _at[1])
	if (_at[0] >= 0.0 and _at[1] >= 0.0) or (other >= 0.0 and (other < NEXT_AT or fast < 0.5)):
		return
	var first := 0 if _rate > 0.0 else 1
	var next := first if absf(_lag[first]) >= absf(_lag[1 - first]) - 0.01 else 1 - first
	if _at[next] >= 0.0:
		next = 1 - next
	if absf(_lag[next]) > (TIDIES if _still > TIDY_AFTER else STARTS):
		_from[next] = _lag[next]
		_at[next] = 0.0


func _place(side: int) -> Vector3:
	var skeleton := get_skeleton()
	return skeleton.global_transform * skeleton.get_bone_global_pose(_legs[side * 3 + 2]).origin


func _pose() -> void:
	var skeleton := get_skeleton()
	var into := skeleton.global_basis.orthonormalized().inverse() * boss.global_basis.orthonormalized()
	var out := into.inverse()
	var axis := skeleton.global_transform.affine_inverse() * boss.global_position
	var up := into * Vector3.UP
	var feet: Array[Transform3D] = []
	var knees: Array[Vector3] = []
	for side in 2:
		var foot := skeleton.get_bone_global_pose(_legs[side * 3 + 2])
		var by := into * Basis(Vector3.UP, -_lag[side]) * out
		foot.origin = axis + by * (foot.origin - axis)
		foot.basis = by * foot.basis
		var hip := skeleton.get_bone_global_pose(_legs[side * 3]).origin
		var knee := skeleton.get_bone_global_pose(_legs[side * 3 + 1]).origin
		var low := skeleton.get_bone_global_pose(_legs[side * 3 + 2]).origin
		var line := (low - hip).normalized()
		var bow := (knee - hip) - line * (knee - hip).dot(line)
		knees.append(into * Basis(Vector3.UP, -(_lag[side] + _hip_lag) / 2.0) * out * bow)
		feet.append(foot)
	var hands: Array[Array] = []
	for side in _arms.size() / 3:
		hands.append(_plant_hand(skeleton, side, into, axis))
	var tall := _length(skeleton, 0)
	for side in 2:
		if _at[side] >= 0.0:
			var k := _at[side]
			feet[side].origin += up * sin(PI * pow(k, 0.8)) * LIFT * tall * clampf(absf(_from[side]) / STARTS, 0.35, 1.0)
			var tip := into * (Basis(Vector3.UP, -_lag[side]) * Vector3.RIGHT)
			feet[side].basis = Basis(tip.normalized(), -TOE * sin(PI * minf(k * 1.5, 1.0)) * 0.8 + TOE * 0.4 * sin(PI * clampf(k * 2.0 - 1.0, 0.0, 1.0))) * feet[side].basis
	var hips := skeleton.get_bone_global_pose(_hips)
	var by_hips := into * Basis(Vector3.UP, -_hip_lag) * out
	hips.basis = by_hips * hips.basis
	hips.origin = axis + by_hips * (hips.origin - axis)
	var stance := (feet[1].origin - feet[0].origin) * 0.5
	stance -= up * stance.dot(up)
	hips.origin += stance * _aside * OVER_FOOT - up * tall * SINKS * _sink
	skeleton.set_bone_global_pose(_hips, hips)
	var drop := 0.0
	for side in 2:
		drop = maxf(drop, _too_high(skeleton, side, feet[side].origin, up))
	if drop > 0.0:
		hips.origin -= up * drop
		skeleton.set_bone_global_pose(_hips, hips)
	for bone: int in _back:
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = into * Basis(Vector3.UP, (_hip_lag + _lead) / _back.size()) * Basis(Vector3.BACK, clampf(_lead / MOST_LEAD, -1.0, 1.0) * LEANS / _back.size()) * out * pose.basis
		skeleton.set_bone_global_pose(bone, pose)
	for side in 2:
		_reach(skeleton, _legs, side, feet[side], knees[side])
	for side in hands.size():
		_reach(skeleton, _arms, side, hands[side][0], hands[side][1])


## On all fours each hand goes with the foot across from it
func _plant_hand(skeleton: Skeleton3D, side: int, into: Basis, axis: Vector3) -> Array:
	var hand := skeleton.get_bone_global_pose(_arms[side * 3 + 2])
	var shoulder := skeleton.get_bone_global_pose(_arms[side * 3]).origin
	var elbow := skeleton.get_bone_global_pose(_arms[side * 3 + 1]).origin
	var line := (hand.origin - shoulder).normalized()
	var bow := (elbow - shoulder) - line * (elbow - shoulder).dot(line)
	var out := into.inverse()
	var high := (out * (hand.origin - axis)).y * skeleton.global_basis.get_scale().y
	var down := 1.0 - smoothstep(HAND_LOW, HAND_HIGH, high)
	var across := 1 - side
	var by := into * Basis(Vector3.UP, lerpf(_lead, -_lag[across], down)) * out
	hand.origin = axis + by * (hand.origin - axis)
	hand.basis = by * hand.basis
	if _at[across] >= 0.0:
		hand.origin += into * Vector3.UP * sin(PI * _at[across]) * LIFT * down * _length(skeleton, 0)
	return [hand, by * bow]


func _length(skeleton: Skeleton3D, side: int) -> float:
	var knee := skeleton.get_bone_global_pose(_legs[side * 3 + 1]).origin
	return (knee - skeleton.get_bone_global_pose(_legs[side * 3]).origin).length() + (skeleton.get_bone_global_pose(_legs[side * 3 + 2]).origin - knee).length()


func _too_high(skeleton: Skeleton3D, side: int, foot: Vector3, up: Vector3) -> float:
	var way := skeleton.get_bone_global_pose(_legs[side * 3]).origin - foot
	var high := way.dot(up)
	var most := _length(skeleton, side) * 0.995
	return maxf(high - sqrt(maxf(most * most - (way - up * high).length_squared(), 0.0)), 0.0)


func _reach(skeleton: Skeleton3D, limbs: Array, side: int, foot: Transform3D, bow: Vector3) -> void:
	var thigh: int = limbs[side * 3]
	var shin: int = limbs[side * 3 + 1]
	var hip := skeleton.get_bone_global_pose(thigh).origin
	var knee := skeleton.get_bone_global_pose(shin).origin
	var upper := (knee - hip).length()
	var lower := (skeleton.get_bone_global_pose(limbs[side * 3 + 2]).origin - knee).length()
	var way := foot.origin - hip
	var far := clampf(way.length(), absf(upper - lower) + 0.001, (upper + lower) * 0.9995)
	way = way.normalized()
	var along := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var pole := (bow - way * bow.dot(way)).normalized()
	var goal := hip + way * along + pole * sqrt(maxf(upper * upper - along * along, 0.0))
	_swing(skeleton, thigh, knee - hip, goal - hip)
	knee = skeleton.get_bone_global_pose(shin).origin
	_swing(skeleton, shin, skeleton.get_bone_global_pose(limbs[side * 3 + 2]).origin - knee, foot.origin - knee)
	var pose := skeleton.get_bone_global_pose(limbs[side * 3 + 2])
	pose.basis = foot.basis
	skeleton.set_bone_global_pose(limbs[side * 3 + 2], pose)


func _swing(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
