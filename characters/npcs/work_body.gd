## Poses a villager at work over his clips: planted feet, a leaning body and hands led to what they hold
extends NpcTurnSteps

signal stepped(at: Vector3)

const FIST_UP := 0.684
const FIST_ON := 0.316
const FOREARM := 1.14
const MOST_BENT := PI / 4.0
const SWIVELS := 24
const SWIVEL_SPEED := 9.0
const EASE := 9.0
const MOST_LOOK := Vector2(0.75, 0.95)
const TOE_OFF := 0.55
const HEEL_DOWN := 0.22

var live := false
var lean := 0.0
var side := 0.0
var twist := 0.0
var drop := 0.0
var ahead := 0.0
var look := Vector3.INF
## For each side: at, way, roll, on
var hands: Dictionary[String, Dictionary] = {}
var speed := 0.0
var turning := 0.0
var heading := Vector3.BACK
var backwards := false
var left_to_go := INF
## Arms that stay led in a talk, "l", "r" or both
var keeps := ""
var step_time := 0.36
var lift := 0.055
var bent: Dictionary[String, float] = {"l": 0.0, "r": 0.0}

var _weight := 0.0
var _kept := 0.0
var _swivel: Dictionary[String, float] = {}
var _look := Vector2.ZERO
var _wanted: Dictionary[String, Transform3D] = {}
var _stride := 0.0


func _ready() -> void:
	super()
	for bone: String in ["body", "head"]:
		_bones[bone] = get_skeleton().find_bone(bone)
	for part: String in ["upperarm.", "lowerarm.", "tool."]:
		for arm in SIDES:
			_bones[part + arm] = get_skeleton().find_bone(part + arm)


func is_settled() -> bool:
	return _print.is_empty()


func _process_modification_with_delta(delta: float) -> void:
	_weight = move_toward(_weight, 1.0 if live else 0.0, delta * 3.2)
	_kept = move_toward(_kept, 0.0 if keeps == "" or npc.gestures.hands_full else 1.0, delta * 4.0)
	if _weight == 0.0 and _kept == 0.0:
		_print.clear()
		_stepping = ""
		_swivel.clear()
		return
	var share := smoothstep(0.0, 1.0, _weight)
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	for foot in SIDES:
		_wanted[foot] = skeleton.get_bone_global_pose(_bones["foot." + foot])
	_walk(world, delta)
	_pose_body(share)
	for foot in SIDES:
		var at := _wanted[foot]
		if _print.has(foot):
			at = at.interpolate_with(world.affine_inverse() * _print[foot], share)
		_pose_leg(foot, at)
	_pose_head(share, delta)
	for arm: String in hands:
		_pose_arm(arm, hands[arm], maxf(share * _kept, smoothstep(0.0, 1.0, _kept)) if arm in keeps else share, delta)


func _walk(world: Transform3D, delta: float) -> void:
	var moving := speed > 0.02 or absf(turning) > 0.05
	_stride = move_toward(_stride, clampf(speed / 0.5, 0.0, 1.0), delta * 4.0)
	if not live:
		return
	if npc.gestures._steps.is_stepping():
		_print = npc.gestures._steps.hand_over_feet()
	if _print.is_empty() and not moving:
		return
	for foot in SIDES:
		if not _print.has(foot):
			_print[foot] = world * _wanted[foot]
	if _stepping != "":
		_step_time += delta
		if _step_time >= step_time:
			_land(world)
	if _stepping == "":
		_choose(world, moving)
	if _stepping == "":
		if not moving:
			_print.clear()
		return
	var done := clampf(_step_time / step_time, 0.0, 1.0)
	var goal := _goal(world, _stepping, step_time - _step_time)
	var foot := _from[_stepping].interpolate_with(goal, smoothstep(0.0, 1.0, done))
	foot.origin.y += sin(done * PI) * (lift * lerpf(0.45, 1.0, _stride) + 0.6 * absf(goal.origin.y - _from[_stepping].origin.y))
	var pitch := (TOE_OFF * sin(minf(done * 2.0, 1.0) * PI) - HEEL_DOWN * sin(clampf(done * 2.0 - 1.0, 0.0, 1.0) * PI)) * _stride * (0.35 if backwards else 1.0)
	foot.basis = Basis(world.basis.x.normalized(), pitch) * foot.basis
	_print[_stepping] = foot


func _land(world: Transform3D) -> void:
	_print[_stepping] = _goal(world, _stepping, 0.0)
	stepped.emit(_print[_stepping].origin)
	_last = _stepping
	_stepping = ""
	steps += 1


func _choose(world: Transform3D, moving: bool) -> void:
	var worst := 1.0
	for foot in SIDES:
		var goal := world * _wanted[foot]
		var off := _print[foot].basis.get_rotation_quaternion().angle_to(goal.basis.get_rotation_quaternion())
		var far := _print[foot].origin.distance_to(goal.origin)
		var need := maxf(off / (SLIP if moving else SETTLED * 2.0), far / (0.05 if moving else DRIFT))
		if foot == _last:
			need *= 0.4
		if speed > 0.1 and foot != _last:
			need = maxf(need, 1.01)
		if need > worst:
			worst = need
			_stepping = foot
	if _stepping != "":
		_from[_stepping] = _print[_stepping]
		_step_time = 0.0


func _goal(world: Transform3D, foot: String, time: float) -> Transform3D:
	time += step_time * 0.5
	var way := heading * minf(speed * time, left_to_go)
	var about := Transform3D(Basis(Vector3.UP, clampf(turning * time, -0.6, 0.6)), Vector3.ZERO)
	var root := Transform3D(Basis.IDENTITY, world.origin)
	var goal := root * about * root.affine_inverse() * world * _wanted[foot]
	goal.origin += way
	goal.origin.y = ground(goal.origin, world.origin.y) + _wanted[foot].origin.y
	return goal


func ground(at: Vector3, near: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, near + 0.45, at.z), Vector3(at.x, near - 0.45, at.z), 1, [npc.get_rid()])
	var hit := npc.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else near


func _pose_body(share: float) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(_bones["body"])
	var beat := clampf(_step_time / step_time, 0.0, 1.0) if _stepping != "" else 0.0
	var over := (1.0 if _stepping == "r" else -1.0) * sin(beat * PI) * _stride
	var turn := Basis(Vector3.UP, deg_to_rad(twist)) * Basis(Vector3.RIGHT, deg_to_rad(lean + (0.0 if backwards else 4.0 * _stride))) * Basis(Vector3.BACK, deg_to_rad(side) - over * 0.035)
	pose.basis = Basis.IDENTITY.slerp(turn, share) * pose.basis
	pose.origin += Vector3(over * 0.012, -drop - 0.014 * _stride * (1.0 - sin(beat * PI)), ahead) * share
	skeleton.set_bone_global_pose(_bones["body"], pose)


func _pose_head(share: float, delta: float) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(_bones["head"])
	var goal := Vector2.ZERO
	if look != Vector3.INF and live:
		var way := skeleton.get_bone_global_pose(_bones["body"]).basis.orthonormalized().inverse() * (look - pose.origin - Vector3.UP * 0.12)
		goal = Vector2(-atan2(way.y, Vector2(way.x, way.z).length()), atan2(way.x, way.z)).clamp(-MOST_LOOK, MOST_LOOK)
	_look = _look.lerp(goal, 1.0 - exp(-EASE * 0.7 * delta))
	var torso := skeleton.get_bone_global_pose(_bones["body"]).basis.orthonormalized()
	var turn := torso * Basis(Vector3.UP, _look.y * share) * Basis(Vector3.RIGHT, _look.x * share) * torso.inverse()
	pose.basis = turn * pose.basis
	skeleton.set_bone_global_pose(_bones["head"], pose)


func _pose_arm(arm: String, hand: Dictionary, share: float, delta: float) -> void:
	var on: float = share * hand.get("on", 1.0)
	if on <= 0.001:
		_swivel.erase(arm)
		return
	var skeleton := get_skeleton()
	var upper := _bones["upperarm." + arm]
	var lower := _bones["lowerarm." + arm]
	var tool := _bones["tool." + arm]
	var before := [skeleton.get_bone_pose_rotation(upper), skeleton.get_bone_pose_rotation(lower), skeleton.get_bone_pose(tool) if tool >= 0 else Transform3D()]
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var length := shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin)
	var reach := length * FOREARM
	var way := (hand["way"] as Vector3).normalized()
	var to: Vector3 = hand["at"] - shoulder
	var fist := shoulder + to.limit_length((length + reach) * 0.97)
	var span := maxf(shoulder.distance_to(fist), absf(reach - length) + 0.01)
	var line := (fist - shoulder).normalized()
	var out := (Vector3(0.55 if arm == "l" else -0.55, -0.75, -0.35) + (hand.get("elbow", Vector3.ZERO) as Vector3)).normalized()
	var along := (length * length - reach * reach + span * span) / (2.0 * span)
	var high := sqrt(maxf(length * length - along * along, 0.0))
	var first := line.cross(Vector3.UP if absf(line.y) < 0.95 else Vector3.BACK).normalized()
	var second := line.cross(first)
	var best := INF
	var chosen := 0.0
	for i in SWIVELS:
		var angle := TAU * i / SWIVELS
		var spoke := first * cos(angle) + second * sin(angle)
		var fore := (fist - shoulder - line * along - spoke * high).normalized()
		var bend := absf(asin(clampf(fore.dot(way), -1.0, 1.0)))
		var cost := 1.0 - spoke.dot(out) + pow(maxf(bend - 0.45, 0.0) * 6.0, 2.0)
		if _swivel.has(arm):
			cost += 0.25 * absf(angle_difference(angle, _swivel[arm]))
		if cost < best:
			best = cost
			chosen = angle
	_swivel[arm] = chosen if not _swivel.has(arm) else lerp_angle(_swivel[arm], chosen, 1.0 - exp(-SWIVEL_SPEED * delta))
	var elbow := shoulder + line * along + (first * cos(_swivel[arm]) + second * sin(_swivel[arm])) * high
	var direct := (fist - elbow).normalized()
	var across := (way - direct * way.dot(direct)).normalized()
	var fore := direct
	for i in 3:
		var bend := clampf(asin(clampf(fore.dot(way), -1.0, 1.0)), -MOST_BENT, MOST_BENT)
		var tip := atan2(-FIST_ON * sin(bend), FIST_UP + FIST_ON * cos(bend))
		fore = direct * cos(tip) - across * sin(tip)
	bent[arm] = rad_to_deg(asin(clampf(fore.dot(way), -1.0, 1.0)))
	_point(upper, elbow - shoulder)
	var ahead_of := (way - fore * way.dot(fore)).normalized()
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(fore.cross(ahead_of), fore, ahead_of), elbow))
	if tool >= 0:
		var up := (Vector3.UP - way * way.y).normalized() if absf(way.y) < 0.98 else (Vector3.FORWARD - way * way.dot(Vector3.FORWARD)).normalized()
		up = up.rotated(way, deg_to_rad(hand.get("roll", 0.0)))
		skeleton.set_bone_global_pose(tool, Transform3D(Basis(way.cross(up), way, up), fist))
	if on < 0.999:
		skeleton.set_bone_pose_rotation(upper, (before[0] as Quaternion).slerp(skeleton.get_bone_pose_rotation(upper), on))
		skeleton.set_bone_pose_rotation(lower, (before[1] as Quaternion).slerp(skeleton.get_bone_pose_rotation(lower), on))
		if tool >= 0:
			var mixed := (before[2] as Transform3D).interpolate_with(skeleton.get_bone_pose(tool), on)
			skeleton.set_bone_pose_position(tool, mixed.origin)
			skeleton.set_bone_pose_rotation(tool, mixed.basis.get_rotation_quaternion())
