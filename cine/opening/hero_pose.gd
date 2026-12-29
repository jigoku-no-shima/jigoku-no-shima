extends RefCounted

const Hands := preload("res://characters/hands.gd")
const Shapes := preload("res://characters/hand_shapes.gd")
const HANDLE_AT := Vector3(0.001, 0.0325, 0.0)
const FIST := 0.19

var _skeleton: Skeleton3D
var _hands: Hands
var _handles: Dictionary[String, Marker3D] = {}


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_hands = Hands.new()
	_hands.handle_at = HANDLE_AT
	_hands.grips = Shapes.HERO_GRIPS
	_skeleton.add_child(_hands)
	_hands.set_process(false)
	for side: String in ["l", "r"]:
		_handles[side] = Marker3D.new()
		_skeleton.add_child(_handles[side])


func body(place: Vector3, turn: Basis) -> void:
	_place("body", Transform3D(turn * _rest("body").basis, place))


func head(turn: Basis) -> void:
	var carried := _global("body") * _rest("body").affine_inverse() * _rest("head")
	_place("head", Transform3D(turn * carried.basis, carried.origin))


func leg(side: String, ankle: Vector3, turn: Basis, knee_to: Vector3) -> void:
	_bend("upperleg." + side, "lowerleg." + side, ankle, _rest("lowerleg." + side).origin.distance_to(_rest("foot." + side).origin), knee_to)
	_place("foot." + side, Transform3D(turn * _rest("foot." + side).basis, _global("foot." + side).origin))


## palm ZERO: the hand lies along the bar as it points
func arm(side: String, bar: Transform3D, palm: Vector3, elbow_to: Vector3) -> void:
	var lower := "lowerarm." + side
	_bend("upperarm." + side, lower, bar.origin, FIST, elbow_to)
	var pose := _global(lower)
	var way := pose.basis.y.normalized()
	var across := bar.basis.y.slide(way).normalized()
	if way.cross(across).dot(palm) * (1.0 if side == "l" else -1.0) < 0.0:
		across = -across
	pose.basis = Basis(way.cross(across), way, across)
	_place(lower, pose)
	_handles[side].transform = bar


func grip(side: String, radius: float) -> void:
	_hands.grip(side, radius, _handles[side])


func shape(side: String, name_of: StringName, on_bar := false) -> void:
	_hands.hold(side, name_of)
	_hands._hands[side].handle = _handles[side] if on_bar else null


func close_hands() -> void:
	_hands.settle()


func _bend(upper: String, lower: String, goal: Vector3, long: float, bend_to: Vector3) -> void:
	for bone: String in [upper, lower]:
		var index := _skeleton.find_bone(bone)
		_skeleton.set_bone_pose_rotation(index, _skeleton.get_bone_rest(index).basis.get_rotation_quaternion())
	var from := _global(upper)
	var joint := _global(lower)
	var short := from.origin.distance_to(joint.origin)
	var way := from.origin.direction_to(goal)
	var far := clampf(from.origin.distance_to(goal), absf(short - long) + 0.001, short + long - 0.001)
	var along := (short * short - long * long + far * far) / (2.0 * far)
	var bent := from.origin + way * along + bend_to.slide(way).normalized() * sqrt(maxf(short * short - along * along, 0.0))
	from.basis = Basis(Quaternion(from.origin.direction_to(joint.origin), from.origin.direction_to(bent))) * from.basis
	_place(upper, from)
	joint = _global(lower)
	joint.basis = Basis(Quaternion(joint.basis.y.normalized(), joint.origin.direction_to(from.origin + way * far))) * joint.basis
	_place(lower, joint)


func _rest(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))


func _global(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))


func _place(bone: String, pose: Transform3D) -> void:
	_skeleton.set_bone_global_pose(_skeleton.find_bone(bone), pose)
