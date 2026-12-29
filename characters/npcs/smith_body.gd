## Tetsu's body at work: each hand and the tool in it turn as one piece, led by arm and wrist
extends "res://characters/npcs/work_body.gd"

const Shapes := preload("res://characters/hand_shapes.gd")
const HAND := 0.0975
const GRIP_AT := Vector3(0.0108, 0.045, 0.0)
const REACH := 0.985
## How far a handle lies askew in the fist
const ASKEW: Dictionary[String, float] = {"l": 0.3, "r": 0.38}
const GIRTH: Dictionary[String, float] = {"l": 0.0165, "r": 0.013}

var wrist: Dictionary[String, float] = {}
var short: Dictionary[String, float] = {}

var _fingers: Dictionary[String, Array] = {}
var _closed: Dictionary[String, Array] = {}
var _loose: Dictionary[String, Array] = {}


func _ready() -> void:
	super()
	for arm in SIDES:
		_fingers[arm] = Shapes.bones(arm).map(func(bone: String) -> int: return get_skeleton().find_bone(bone))
		var closed := Shapes.grip(Shapes.VILLAGER_GRIPS, GIRTH[arm])
		var loose := Shapes.pose(&"relaxed")
		_closed[arm] = closed if arm == "l" else Shapes.mirrored(closed)
		_loose[arm] = loose if arm == "l" else Shapes.mirrored(loose)


## Starts with both hands on the tools
func settle() -> void:
	_kept = 1.0
	_weight = 1.0


## In the hand's keys "back" is the way the back of the hand faces, "close" how far the fingers are shut
func _pose_arm(arm: String, hand: Dictionary, share: float, delta: float) -> void:
	var on: float = share * hand.get("on", 1.0)
	if on <= 0.001:
		_swivel.erase(arm)
		return
	var skeleton := get_skeleton()
	var out := 1.0 if arm == "l" else -1.0
	var upper := _bones["upperarm." + arm]
	var lower := _bones["lowerarm." + arm]
	var tool := _bones["tool." + arm]
	var palm: int = _fingers[arm][0]
	var led: Array[int] = [upper, lower, palm, tool]
	var before: Array[Transform3D] = []
	for bone in led:
		before.append(skeleton.get_bone_pose(bone))
	var way := (hand["way"] as Vector3).normalized()
	var back := (hand["back"] as Vector3).slide(way).normalized()
	var knuckles := back.cross(way) * out
	var skew := ASKEW[arm]
	var ahead_of := way * cos(skew) - knuckles * sin(skew)
	var fingers := knuckles * cos(skew) + way * sin(skew)
	var fist_basis := Basis(fingers.cross(ahead_of), fingers, ahead_of)
	var held_at := fist_basis * (GRIP_AT * Vector3(out, 1.0, 1.0))
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var length := shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin)
	var to: Vector3 = hand["at"] - held_at - shoulder
	var joint := shoulder + to.limit_length((length + HAND) * REACH)
	short[arm] = maxf(to.length() - (length + HAND) * REACH, 0.0)
	var span := maxf(shoulder.distance_to(joint), length - HAND + 0.01)
	var line := (joint - shoulder).normalized()
	joint = shoulder + line * span
	var along := (length * length - HAND * HAND + span * span) / (2.0 * span)
	var high := sqrt(maxf(length * length - along * along, 0.0))
	var outward := (Vector3(0.7 * out, -0.6, -0.5) + (hand.get("elbow", Vector3.ZERO) as Vector3)).normalized()
	var first := line.cross(Vector3.UP if absf(line.y) < 0.95 else Vector3.BACK).normalized()
	var second := line.cross(first)
	if hand.get("firm", false):
		_swivel[arm] = atan2(second.dot(outward), first.dot(outward))
	else:
		_swivel[arm] = _find_swivel(arm, joint - shoulder - line * along, first * high, second * high, fingers, outward, delta)
	var elbow := shoulder + line * along + (first * cos(_swivel[arm]) + second * sin(_swivel[arm])) * high
	var fore := (joint - elbow).normalized()
	wrist[arm] = rad_to_deg(fore.angle_to(fingers))
	_point(upper, elbow - shoulder)
	var ahead := (Basis(Quaternion(fingers, fore)) * ahead_of).slide(fore).normalized()
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(fore.cross(ahead), fore, ahead), elbow))
	var grip := smoothstep(0.0, 1.0, hand.get("close", 1.0) as float)
	for i in range(1, _fingers[arm].size()):
		skeleton.set_bone_pose_rotation(_fingers[arm][i], (_loose[arm][i] as Quaternion).slerp(_closed[arm][i], grip))
	skeleton.set_bone_global_pose(palm, Transform3D(fist_basis * Basis((_closed[arm][0] as Quaternion)), joint))
	skeleton.set_bone_global_pose(tool, Transform3D(Basis(knuckles, way, -back * out), joint + held_at))
	if on < 0.999:
		for i in led.size():
			var mixed := before[i].interpolate_with(skeleton.get_bone_pose(led[i]), on)
			skeleton.set_bone_pose_position(led[i], mixed.origin)
			skeleton.set_bone_pose_rotation(led[i], mixed.basis.get_rotation_quaternion())


## The turn of the elbow that keeps the wrist straightest
func _find_swivel(arm: String, reach: Vector3, first: Vector3, second: Vector3, fingers: Vector3, outward: Vector3, delta: float) -> float:
	var best := INF
	var chosen := 0.0
	for i in SWIVELS:
		var angle := TAU * i / SWIVELS
		var spoke := first * cos(angle) + second * sin(angle)
		var bow := (reach - spoke).angle_to(fingers)
		var cost := (1.0 - spoke.normalized().dot(outward)) * 0.6 + bow * 0.5 + pow(maxf(bow - 0.9, 0.0) * 4.0, 2.0)
		if _swivel.has(arm):
			cost += 0.2 * absf(angle_difference(angle, _swivel[arm]))
		if cost < best:
			best = cost
			chosen = angle
	return chosen if not _swivel.has(arm) else lerp_angle(_swivel[arm], chosen, 1.0 - exp(-SWIVEL_SPEED * delta))
