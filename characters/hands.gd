## Closes the fingers of a Skeleton3D round what its hands hold. No clip moves these bones, so a pose stays until the next one
extends Node

const Shapes := preload("res://characters/hand_shapes.gd")
const FOLLOW := 16.0
const MOST_LEAN := deg_to_rad(45.0)

class Hand:
	var bones: Array[int] = []
	var rest: Transform3D
	var shape: StringName
	var radius := -1.0
	var handle: Node3D
	var axis := Vector3.AXIS_Y
	var lean := Quaternion.IDENTITY
	var now: Array = []
	var goal: Array = []
	var busy := true

## Where a handle sits, from the wrist. Zero if the clips already lead the handle after the bent wrist
var handle_at := Vector3.ZERO
var grips := Shapes.VILLAGER_GRIPS

var _skeleton: Skeleton3D
var _hands: Dictionary[String, Hand] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_skeleton = get_parent() as Skeleton3D
	for side: String in ["l", "r"]:
		var hand := Hand.new()
		for bone in Shapes.bones(side):
			hand.bones.append(_skeleton.find_bone(bone))
		if hand.bones.has(-1):
			continue
		hand.rest = _skeleton.get_bone_rest(hand.bones[0])
		_hands[side] = hand
		hold(side, &"relaxed")
		hand.now = hand.goal.duplicate()


func hold(side: String, shape: StringName) -> void:
	var hand := _hands.get(side) as Hand
	if hand == null or hand.shape == shape:
		return
	hand.shape = shape
	hand.radius = -1.0
	hand.handle = null
	_aim(side, Shapes.pose(shape))


## Closes the hand round a bar. The wrist turns with the handle, a line through that node along one of its axes
func grip(side: String, radius: float, handle: Node3D = null, axis := Vector3.AXIS_Y) -> void:
	var hand := _hands.get(side) as Hand
	if hand == null:
		return
	hand.handle = handle
	hand.axis = axis
	if hand.shape == &"" and is_equal_approx(hand.radius, radius):
		return
	hand.shape = &""
	hand.radius = radius
	_aim(side, Shapes.grip(grips, radius))


func fist(side: String) -> void:
	grip(side, Shapes.FIST)


func is_closed(side: String) -> bool:
	return _hands.has(side) and _hands[side].shape == &""


## Skips the closing, for a film that starts in the middle
func settle() -> void:
	_process(10.0)


func _aim(side: String, turns: Array) -> void:
	_hands[side].goal = turns if side == "l" else Shapes.mirrored(turns)
	_hands[side].busy = true


func _process(delta: float) -> void:
	var share := 1.0 - exp(-FOLLOW * delta)
	for side in _hands:
		var hand := _hands[side]
		var lean := _lean(hand)
		if not hand.busy and lean.angle_to(hand.lean) < 0.002:
			continue
		hand.lean = hand.lean.slerp(lean, share)
		var left := 0.0
		for i in hand.bones.size():
			var turn := (hand.now[i] as Quaternion).slerp(hand.goal[i], share)
			hand.now[i] = turn
			left = maxf(left, turn.angle_to(hand.goal[i]))
			if i > 0:
				_skeleton.set_bone_pose_rotation(hand.bones[i], turn)
		hand.now[-1] = (hand.now[-1] as Vector3).lerp(hand.goal[-1], share)
		hand.busy = left > 0.002
		_skeleton.set_bone_pose_rotation(hand.bones[0], hand.rest.basis.get_rotation_quaternion() * hand.lean * hand.now[0])
		_skeleton.set_bone_pose_position(hand.bones[0], hand.rest * (handle_at - hand.lean * (handle_at - (hand.now[-1] as Vector3))))


func _lean(hand: Hand) -> Quaternion:
	if not is_instance_valid(hand.handle):
		return Quaternion.IDENTITY
	var fore := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(hand.bones[0]))
	var way := ((fore.basis * hand.rest.basis).inverse() * hand.handle.global_basis[hand.axis]).normalized()
	way *= signf(way.z) if way.z != 0.0 else 1.0
	var lean := Quaternion(Vector3.BACK, way)
	return Quaternion.IDENTITY.slerp(lean, minf(1.0, MOST_LEAN / maxf(lean.get_angle(), 0.001)))
