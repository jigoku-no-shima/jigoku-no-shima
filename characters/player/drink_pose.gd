class_name DrinkPose
extends SkeletonModifier3D

const EYES := ^"LeafHair"
const MOUTH := Vector3(0.0, 0.818, 0.084)
const CHEST := Vector3(-0.055, 0.665, 0.175)
const FLICK := 0.14
const GULPS: Array[float] = [0.38, 0.52, 0.66]
const GULP_TIME := 0.13
const TAIL := 1.35
const STOPPED_FADE := 0.12
const SHUT := 0.86
const ASIDE := deg_to_rad(16.0)
const FIST_MIDDLE := Vector3(0.0, 0.19, 0.0)
const BACK_OF_HAND := Vector3(-0.036, 0.185, 0.0)
const ELBOW_OUT := Vector3(0.65, -0.75, 0.05)
const MASKS := {&"oni_mask": 0.033}
const QUIET: Array[StringName] = [&"Drink", &"Idle", &"Walk"]

var player: Player
var bottle: Bottle
var time: float = 0.0
var stopped: bool = false

var _fade: float = 1.0
var _reach: float = 0.0
var _borrowed: bool = false
var _skin: ShaderMaterial


func _ready() -> void:
	var skeleton := get_skeleton()
	_skin = (skeleton.get_node(^"Cube") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	var hat := player.equipment.get_equipped(&"head")
	_reach = MASKS.get(hat.id, 0.0) if hat != null else 0.0


func _process(delta: float) -> void:
	var before := time
	time += delta
	if before < FLICK and time >= FLICK and is_instance_valid(bottle) and not stopped:
		bottle.flick_cork()
	if player.state_machine.current_state.name not in QUIET or (_borrowed and player.equipment.weapon_model() != null):
		stopped = true
	if stopped:
		_fade = move_toward(_fade, 0.0, delta / STOPPED_FADE)
	if _fade == 0.0 or time >= TAIL:
		queue_free()


func _exit_tree() -> void:
	_show_face(0.0, 0.0, Transform3D.IDENTITY)
	if is_instance_valid(bottle):
		bottle.drinking = 0.0
		if _borrowed:
			bottle.queue_free()


## The last bottle leaves the bag as it is drunk, so a copy stays in the hand until he has lowered it
func keep_bottle() -> void:
	var copy := bottle.duplicate() as Bottle
	bottle.get_parent().add_child(copy)
	copy.drinking = bottle.drinking
	copy.at_mouth = bottle.at_mouth
	copy.transform = bottle.transform
	copy.lose_cork()
	bottle = copy
	_borrowed = true


func _beat(points: Array[Vector2]) -> float:
	for i in range(1, points.size()):
		if time < points[i].x:
			return lerpf(points[i - 1].y, points[i].y, smoothstep(points[i - 1].x, points[i].x, time))
	return points[-1].y


func _gulp() -> float:
	for at in GULPS:
		if time > at and time < at + GULP_TIME:
			return sin((time - at) / GULP_TIME * PI)
	return 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var gulp := _gulp()
	var hold := _beat([Vector2(0.0, 0.0), Vector2(0.13, 1.0), Vector2(0.95, 1.0), Vector2(1.2, 0.0)]) * _fade
	var lift := _beat([Vector2(0.17, 0.0), Vector2(0.34, 1.0), Vector2(0.77, 1.0), Vector2(0.94, 0.0)])
	var tip := _beat([Vector2(0.3, 0.0), Vector2(0.7, 1.0)])
	var back := (_beat([Vector2(0.18, -4.0), Vector2(0.36, 9.0), Vector2(0.68, 25.0), Vector2(0.76, 25.0), Vector2(0.92, 2.0), Vector2(1.1, 0.0), Vector2(1.2, -9.0), Vector2(TAIL, 0.0)]) + gulp * 4.0) * _fade
	var wipe := _beat([Vector2(0.88, 0.0), Vector2(0.99, 1.0), Vector2(1.14, 1.0), Vector2(TAIL, 0.0)]) * _fade
	var body := skeleton.find_bone("body")
	var chest := skeleton.get_bone_global_pose(body)
	chest.origin.y += gulp * 0.006 * _fade
	chest.basis = chest.basis * Basis(Vector3.RIGHT, deg_to_rad(-back * 0.22))
	skeleton.set_bone_global_pose(body, chest)
	var way := chest.basis.orthonormalized()
	var head := skeleton.find_bone("head")
	var rest := skeleton.get_bone_global_rest(head)
	var head_pose := skeleton.get_bone_global_pose(head)
	var level := way * Basis(Vector3.RIGHT, deg_to_rad(-back)) * rest.basis.orthonormalized()
	head_pose.basis = head_pose.basis.orthonormalized().slerp(level, _beat([Vector2(0.0, 0.0), Vector2(0.15, 1.0), Vector2(1.2, 1.0), Vector2(TAIL, 0.0)]) * _fade)
	skeleton.set_bone_global_pose(head, head_pose)
	var in_head := head_pose * rest.affine_inverse()
	var narrow := _beat([Vector2(0.2, 0.0), Vector2(0.36, 0.5), Vector2(0.44, 1.0), Vector2(0.78, 1.0), Vector2(0.92, 0.0), Vector2(1.08, 0.0), Vector2(1.18, 0.75), Vector2(TAIL, 0.0)])
	var open := _beat([Vector2(0.2, 0.0), Vector2(0.31, 1.0), Vector2(0.76, 1.0), Vector2(0.83, 0.15), Vector2(0.9, 0.55), Vector2(0.99, 0.0)])
	_show_face(open * _fade, narrow * SHUT * _fade, in_head.affine_inverse())
	var mouth := in_head * (MOUTH + Vector3.BACK * _reach)
	if is_instance_valid(bottle) and hold > 0.0:
		_raise_bottle(skeleton, way, mouth, hold, lift, tip)
	if wipe > 0.0 and _reach == 0.0:
		_wipe_mouth(skeleton, way, in_head, wipe)


func _raise_bottle(skeleton: Skeleton3D, way: Basis, mouth: Vector3, hold: float, lift: float, tip: float) -> void:
	var up := deg_to_rad(lerpf(4.0, 30.0, tip))
	var out := way * Vector3(-sin(ASIDE) * cos(up), sin(up), cos(ASIDE) * cos(up))
	var side := (-out).cross(way.y).normalized()
	var at_mouth := Transform3D(Basis(side, -out, side.cross(-out)), mouth + out * (bottle.spout - 0.004))
	var upright := way * Basis(Vector3.RIGHT, 0.25)
	var rest := skeleton.get_bone_global_pose(skeleton.find_bone("body")) * skeleton.get_bone_global_rest(skeleton.find_bone("body")).affine_inverse()
	var at_chest := Transform3D(upright, rest * CHEST - upright.y * bottle.grip)
	var place := at_chest.interpolate_with(at_mouth, lift)
	var right := (way * Vector3.LEFT).slide(place.basis.y.normalized()).normalized()
	var touch := place * Vector3(0.0, bottle.grip, 0.0) + right * bottle.girth
	var hand := _reach_arm(skeleton, "r", touch, right, FIST_MIDDLE + Vector3.RIGHT * bottle.girth, way * (ELBOW_OUT * Vector3(-1.0, 1.0, 1.0)), hold)
	bottle.at_mouth = (bottle.get_parent() as Node3D).transform.affine_inverse() * hand.affine_inverse() * place
	bottle.drinking = hold


func _wipe_mouth(skeleton: Skeleton3D, way: Basis, in_head: Transform3D, wipe: float) -> void:
	var swipe := _beat([Vector2(0.96, -0.03), Vector2(1.14, 0.045)])
	var touch := in_head * (MOUTH + Vector3(swipe, -0.022, 0.004 - absf(swipe) * 0.25))
	_reach_arm(skeleton, "l", touch, way * Vector3.BACK, BACK_OF_HAND, way * ELBOW_OUT, wipe)


## Puts one point of a hand on a spot with the elbow bent its own way. Returns where the forearm goes at full weight
func _reach_arm(skeleton: Skeleton3D, side: String, touch: Vector3, facing: Vector3, point: Vector3, elbow_way: Vector3, weight: float) -> Transform3D:
	var upper := skeleton.find_bone("upperarm." + side)
	var lower := skeleton.find_bone("lowerarm." + side)
	var upper_pose := skeleton.get_bone_global_pose(upper)
	var lower_pose := skeleton.get_bone_global_pose(lower)
	var shoulder := upper_pose.origin
	var bone := shoulder.distance_to(lower_pose.origin)
	var arm := point.length()
	var gap := clampf(shoulder.distance_to(touch), absf(bone - arm) + 0.002, bone + arm - 0.002)
	var toward := shoulder.direction_to(touch)
	var along := (bone * bone - arm * arm + gap * gap) / (2.0 * gap)
	var elbow := shoulder + toward * along + elbow_way.slide(toward).normalized() * sqrt(maxf(bone * bone - along * along, 0.0))
	var line := elbow.direction_to(touch)
	var across := facing.slide(line).normalized()
	var hand := Transform3D(Basis(across, line, across.cross(line)) * Basis(Vector3.BACK, atan2(point.x, point.y)), elbow)
	var raised := Basis(Quaternion(upper_pose.basis.y.normalized(), shoulder.direction_to(elbow))) * upper_pose.basis.orthonormalized()
	upper_pose.basis = upper_pose.basis.orthonormalized().slerp(raised, weight)
	skeleton.set_bone_global_pose(upper, upper_pose)
	lower_pose.origin = skeleton.get_bone_global_pose(lower).origin
	lower_pose.basis = lower_pose.basis.orthonormalized().slerp(hand.basis, weight)
	skeleton.set_bone_global_pose(lower, lower_pose)
	return hand


func _show_face(open: float, narrow: float, to_head: Transform3D) -> void:
	_skin.set_shader_parameter(&"mouth", open)
	_skin.set_shader_parameter(&"to_head", Projection(to_head))
	get_skeleton().get_node(EYES).shut = narrow
