## His body and what he holds as round shapes that taper, so his chains can lie against them
extends RefCounted

const SHAPES: Array[Array] = [
	["Hips", "Spine2", 0.3, 0.31, 0.0],
	["Spine2", "Neck", 0.33, 0.31, 0.0],
	["Neck", "Head", 0.3, 0.3, 0.6],
	["LeftUpLeg", "LeftLeg", 0.29, 0.31, 0.2],
	["RightUpLeg", "RightLeg", 0.29, 0.31, 0.2],
	["LeftLeg", "LeftFoot", 0.28, 0.13, 0.0],
	["RightLeg", "RightFoot", 0.28, 0.13, 0.0],
	["LeftFoot", "LeftToeBase", 0.15, 0.19, 0.3],
	["RightFoot", "RightToeBase", 0.15, 0.19, 0.3],
	["LeftArm", "LeftForeArm", 0.22, 0.19, 0.0],
	["RightArm", "RightForeArm", 0.22, 0.19, 0.0],
	["LeftForeArm", "LeftHand", 0.12, 0.13, 0.0],
	["RightForeArm", "RightHand", 0.12, 0.13, 0.0],
	["LeftHand", "LeftHandMiddle1", 0.12, 0.13, 0.35],
	["RightHand", "RightHandMiddle1", 0.12, 0.13, 0.35],
]
const SHAFT := 0.075
const JUMP := 1.5
const HERO := 0.3
const HERO_LOW := 0.0
const HERO_HIGH := 3.5
const CLEAR := 0.46
const SHOULDER := 2.0
const FLAT := Vector3(1.0, 0.0, 1.0)

var _from: PackedVector3Array = []
var _to: PackedVector3Array = []
var _from_before: PackedVector3Array = []
var _to_before: PackedVector3Array = []
var _wide: PackedFloat32Array = []
var _wide_end: PackedFloat32Array = []
var _bones: Array[PackedInt32Array] = []
var _shafts: Array[MeshInstance3D] = []

func begin(skeleton: Skeleton3D, shafts: Array[MeshInstance3D]) -> void:
	_shafts = shafts
	for shape in SHAPES:
		_bones.append(PackedInt32Array([skeleton.find_bone("mixamorig_" + shape[0]), skeleton.find_bone("mixamorig_" + shape[1])]))
		_wide.append(shape[2])
		_wide_end.append(shape[3])
	for shaft in shafts:
		_wide.append(SHAFT)
		_wide_end.append(SHAFT)
	_wide.append(HERO)
	_wide_end.append(HERO)
	_from.resize(_wide.size())
	_to.resize(_wide.size())
	take(skeleton, null, skeleton.global_transform)
	take(skeleton, null, skeleton.global_transform)

func take(skeleton: Skeleton3D, hero: Player, place: Transform3D) -> void:
	var moved := _from.duplicate()
	var moved_to := _to.duplicate()
	for i in SHAPES.size():
		var a := place * skeleton.get_bone_global_pose(_bones[i][0]).origin
		var b := place * skeleton.get_bone_global_pose(_bones[i][1]).origin
		_from[i] = a
		_to[i] = b + (b - a) * (SHAPES[i][4] as float)
	for i in _shafts.size():
		var box := _shafts[i].get_aabb()
		var middle := box.get_center()
		var along := box.get_longest_axis() * box.get_longest_axis_size() / 2.0
		var on := _shafts[i].is_visible_in_tree()
		_from[SHAPES.size() + i] = _shafts[i].get_global_transform_interpolated() * (middle - along) if on else Vector3.DOWN * 1000.0
		_to[SHAPES.size() + i] = _shafts[i].get_global_transform_interpolated() * (middle + along) if on else Vector3.DOWN * 999.0
	var feet := hero.get_global_transform_interpolated().origin if hero != null else Vector3.DOWN * 1000.0
	_from[-1] = feet + Vector3.UP * HERO_LOW
	_to[-1] = feet + Vector3.UP * HERO_HIGH
	for i in _from.size():
		if moved[i].distance_to(_from[i]) > JUMP:
			moved[i] = _from[i]
			moved_to[i] = _to[i]
	_from_before = moved
	_to_before = moved_to

func hero_feet() -> Vector3:
	return _from[-1]

## How far out a chain may reach on the side of the hero, seen from this middle
func room_to_hero(middle: Vector3) -> float:
	return ((_from[-1] - middle) * FLAT).length() - CLEAR

## Keeps a point in front of the hero, never in him or behind him, seen from this middle
func before_hero(point: Vector3, middle: Vector3) -> Vector3:
	var to := (_from[-1] - middle) * FLAT
	var out := (point - middle) * FLAT
	var away := to.length()
	var far := out.length()
	if away <= CLEAR or far < 0.01:
		return point
	var off := absf(out.signed_angle_to(to, Vector3.UP))
	var half := asin(CLEAR / away)
	var turned := minf(off, half)
	var most := away * cos(turned) - sqrt(maxf(CLEAR * CLEAR - pow(away * sin(turned), 2.0), 0.0)) + (off - turned) * SHOULDER
	return point - out * maxf(1.0 - most / far, 0.0)

## The shapes a point can meet within this reach, but for some
func near(point: Vector3, reach: float, without: PackedInt32Array) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for i in _from.size():
		var along := _to[i] - _from[i]
		var t := clampf((point - _from[i]).dot(along) / maxf(along.length_squared(), 0.0001), 0.0, 1.0)
		if not without.has(i) and point.distance_to(_from[i] + along * t) < maxf(_wide[i], _wide_end[i]) + reach:
			found.append(i)
	return found

## Where a point ends up outside of them. k runs from the last picture to this one
func out_of(point: Vector3, shapes: PackedInt32Array, k: float) -> Vector3:
	for i in shapes:
		var a := _from_before[i].lerp(_from[i], k)
		var along := _to_before[i].lerp(_to[i], k) - a
		var t := clampf((point - a).dot(along) / maxf(along.length_squared(), 0.0001), 0.0, 1.0)
		var off := point - a - along * t
		var room := lerpf(_wide[i], _wide_end[i], t)
		var far := off.length_squared()
		if far < room * room and far > 0.000001:
			point += off * (room / sqrt(far) - 1.0)
	return point
