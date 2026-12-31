extends SkeletonModifier3D

const TUB_AHEAD := 0.88
const RIM := 0.85
const SIT := 0.08
const HEAD_SIZE := 0.86
const HEAD_HIGH := 0.4
const HEAD_BACK := 0.35
const HEAD_OUT := 0.62
const HANDS_APART := 0.92
const FOREARM := 0.78
const UPPER_ARM := 0.74
const ARM_SLACK := 1.18
const SHORTEST_ARM := 0.75
const HOLD_OUT := 0.605
const HOLD_LOW := 0.175
const HOOKS: Array[float] = [0.9, 0.91]
const SHOULDER := Vector3(0.22, 0.38, 0.0)
const ELBOW := Vector3(0.4, 0.15, 0.34)
const SLIDES_BY := 0.5
const GRIPS_FROM := 0.6
const GAP_FOR_HANDS := 0.2
const LETS_GO := 3.12
const REACHES := 0.8
const LET_GO := 3.34
const TINY := 0.02
const NECK_SIZE := 0.8
const CHEST_SIZE := 0.62
const AJAR := 0.06
const GAPE := 0.3
const SHUT_BY := 2.62
const FREE_BY := 3.06
const SIDES: Array[StringName] = [&".l", &".r"]
const SEATED: Array[StringName] = [&"hips", &"spine", &"chest", &"neck", &"head", &"tub", &"upperarm.l", &"lowerarm.l", &"hand.l", &"upperarm.r", &"lowerarm.r", &"hand.r", &"upperleg.l", &"upperleg.r"]
const HANDS_NEAR := 24.0
const FINGER_THICK := 0.1
const HAIR_THICK := 0.12
const HAIR_TIP := Vector3(0.05, 0.56, 0.05)
const DROP_RATE := 14.0
const FADE := 0.12
const PIECES := 6
const PIECE_WIDE := 0.8
const PIECE_LOW := 0.7
const NUDGE := 0.14

var inside := 0.0
var open := 0.0
var yaw := 0.0
var peek := 0.0
var grip := 0.0
var hop := 0.0
var gulp := 0.0
var jerk := 0.0
var shake := 0.0
var head_now := Transform3D.IDENTITY
var tub_now := Transform3D.IDENTITY
var hands_now: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]

var _ids: Dictionary[StringName, int] = {}
var _clock := 0.0
var _rattle := 0.0
@onready var _player: AnimationPlayer = owner.get_node(^"Model/AnimationPlayer")
var _lifts: Array[float] = [0.0, 0.0]
var _aside: Array[Vector3] = []
var _ray := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	var skeleton := get_skeleton()
	for bone in skeleton.get_bone_count():
		_ids[StringName(skeleton.get_bone_name(bone))] = bone
	_ray.collision_mask = 1
	_ray.exclude = [(owner as CollisionObject3D).get_rid()]

func rest() -> void:
	open = 0.0
	yaw = 0.0
	peek = 0.0
	grip = 0.0
	hop = 0.0
	calm()

func knock() -> void:
	_rattle = 1.0

func calm() -> void:
	gulp = 0.0
	jerk = 0.0
	shake = 0.0

func tub_place() -> Transform3D:
	var body := (owner as Node3D).global_transform
	return Transform3D(Basis(Vector3.UP, body.basis.get_euler().y + yaw), body * Vector3(0.0, 0.0, -TUB_AHEAD))

func ground_at(at: Vector3) -> float:
	_ray.from = at + Vector3.UP * 0.6
	_ray.to = at + Vector3.DOWN * 0.8
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	while not hit.is_empty() and hit.collider is CharacterBody3D:
		_ray.exclude = _ray.exclude + [hit.rid]
		hit = get_world_3d().direct_space_state.intersect_ray(_ray)
	return (hit.position as Vector3).y if not hit.is_empty() else -INF

func _process_modification_with_delta(delta: float) -> void:
	_clock += delta
	_rattle *= exp(-9.0 * delta)
	if _player.current_animation == &"entrance":
		inside = 1.0 - smoothstep(SHUT_BY, FREE_BY, _player.current_animation_position)
	elif inside > 0.0:
		inside = move_toward(inside, 0.0, delta / FADE)
	var skeleton := get_skeleton()
	var world := skeleton.global_transform
	if gulp != 0.0 or jerk != 0.0 or shake != 0.0:
		_spit(skeleton)
	if _rattle > 0.02 and inside < 1.0:
		_turn(skeleton, &"tub", Vector3(0.09 * _rattle * sin(_clock * 55.0), 0.0, 0.0))
	if _player.current_animation == &"tub_break" and (owner as AkanameGiant).broken:
		_push_pieces(skeleton, world)
	else:
		_aside.clear()
	if inside < 1.0:
		_move_fingers(skeleton)
		_stay_above(skeleton, world, delta)
	if inside > 0.0:
		_sit_in_tub(skeleton, world)
		if inside < 1.0:
			_lift_bone(skeleton, world, &"jaw", Vector3(0.0, 0.45, 0.2), &"head")
			_lift_bone(skeleton, world, &"jaw", Vector3(0.0, 0.7, 0.1), &"head")
			for end in SIDES:
				_lift_hair(skeleton, world, end)
	if _player.current_animation == &"entrance" and grip > 0.0 and inside < 1.0:
		_hold_rim(skeleton, smoothstep(0.0, REACHES, grip) * (1.0 - smoothstep(LETS_GO, LET_GO, _player.current_animation_position)))
	head_now = world * skeleton.get_bone_global_pose(_ids[&"head"])
	tub_now = world * skeleton.get_bone_global_pose(_ids[&"tub"])
	for side in 2:
		hands_now[side] = world * skeleton.get_bone_global_pose(_ids[&"finger2" + SIDES[side]])

func _push_pieces(skeleton: Skeleton3D, world: Transform3D) -> void:
	var hero := (owner as AkanameGiant).get_player()
	if hero == null:
		return
	_aside.resize(PIECES)
	for i in PIECES:
		var bone := _ids[StringName("tub_bone_%d" % (i + 1))]
		var pose := skeleton.get_bone_global_pose(bone)
		var off := world * pose.origin + _aside[i] - hero.global_position
		if absf(off.y) < PIECE_LOW:
			off.y = 0.0
			_aside[i] += off.normalized() * clampf(PIECE_WIDE - off.length(), 0.0, NUDGE)
		pose.origin += world.basis.inverse() * _aside[i]
		skeleton.set_bone_global_pose(bone, pose)

func _turn(skeleton: Skeleton3D, bone: StringName, by: Vector3, size := 1.0) -> void:
	var pose := skeleton.get_bone_pose(_ids[bone])
	pose.basis = pose.basis * Basis.from_euler(by) * Basis.from_scale(Vector3.ONE * size)
	skeleton.set_bone_pose(_ids[bone], pose)

func _spit(skeleton: Skeleton3D) -> void:
	_turn(skeleton, &"neck", Vector3(0.22 * gulp - 0.3 * jerk, 0.0, 0.25 * shake), 1.0 + 0.4 * gulp)
	_turn(skeleton, &"head", Vector3(0.18 * gulp - 0.32 * jerk, 0.0, 0.3 * shake), 1.0 / (1.0 + 0.4 * gulp))
	_turn(skeleton, &"jaw", Vector3(0.55 * maxf(jerk, 0.0) - 0.12 * gulp, 0.0, 0.0), 1.0 + 0.32 * gulp)

func _move_fingers(skeleton: Skeleton3D) -> void:
	for side in 2:
		var way := 1.0 if side == 0 else -1.0
		var phase := _clock * 2.1 + side * 1.9
		var lift := -0.3 * pow(maxf(sin(phase), 0.0), 3.0) - 0.05 * sin(_clock * 5.3 + side)
		_turn(skeleton, &"finger1" + SIDES[side], Vector3(0.0, 0.0, way * lift))
		_turn(skeleton, &"finger2" + SIDES[side], Vector3(0.0, 0.0, way * -0.25 * pow(maxf(sin(phase - 0.7), 0.0), 3.0)))

func _stay_above(skeleton: Skeleton3D, world: Transform3D, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(world.origin) > HANDS_NEAR:
		return
	_lift_bone(skeleton, world, &"jaw", Vector3(0.0, 0.45, 0.2), &"head")
	for side in 2:
		var end := SIDES[side]
		var low := INF
		var ground := -INF
		for part: Array in [[&"finger2", Vector3(0.0, 0.27, 0.16)], [&"finger2", Vector3(0.0, 0.27, -0.16)], [&"hand", Vector3.ZERO]]:
			var at := world * (skeleton.get_bone_global_pose(_ids[part[0] + end]) * (part[1] as Vector3))
			var floor_y := ground_at(at)
			if at.y - floor_y < low:
				low = at.y - floor_y
				ground = floor_y
		var lift := maxf(FINGER_THICK - low, 0.0) if ground > -INF else 0.0
		_lifts[side] = lift if lift > _lifts[side] or delta <= 0.0 else lerpf(lift, _lifts[side], exp(-DROP_RATE * delta))
		if _lifts[side] > 0.001:
			_reach(skeleton, end, world.basis.inverse() * (Vector3.UP * _lifts[side]))
		_lift_hair(skeleton, world, end)

func _lift_hair(skeleton: Skeleton3D, world: Transform3D, end: StringName) -> void:
	_lift_bone(skeleton, world, &"lock1" + end, Vector3.ZERO, &"lock1" + end)
	_lift_bone(skeleton, world, &"lock2" + end, HAIR_TIP, &"lock2" + end)
	_lift_bone(skeleton, world, &"drool2" + end, Vector3(0.0, 0.2, 0.0), &"drool2" + end)

func _lift_bone(skeleton: Skeleton3D, world: Transform3D, low: StringName, tip: Vector3, moved: StringName) -> void:
	var pose := skeleton.get_bone_global_pose(_ids[low])
	var at := world * (pose * tip)
	var under := ground_at(at) + HAIR_THICK - minf(at.y, (world * pose.origin).y)
	if under <= 0.0:
		return
	var up := skeleton.get_bone_global_pose(_ids[moved])
	up.origin += world.basis.inverse() * (Vector3.UP * under)
	skeleton.set_bone_global_pose(_ids[moved], up)

func _reach(skeleton: Skeleton3D, end: StringName, by: Vector3) -> void:
	var upper := skeleton.get_bone_global_pose(_ids[&"upperarm" + end])
	var lower := skeleton.get_bone_global_pose(_ids[&"lowerarm" + end])
	var hand := skeleton.get_bone_global_pose(_ids[&"hand" + end])
	var goal := hand.origin + by
	var long := upper.origin.distance_to(lower.origin)
	var short := lower.origin.distance_to(hand.origin)
	var line := goal - upper.origin
	var span := clampf(line.length(), absf(long - short) + 0.01, long + short - 0.01)
	var along := line.normalized()
	var bend := lower.origin - upper.origin
	bend = (bend - along * bend.dot(along)).normalized()
	var part := (long * long - short * short + span * span) / (2.0 * span)
	var elbow := upper.origin + along * part + bend * sqrt(maxf(long * long - part * part, 0.0))
	upper.basis = Basis(Quaternion((lower.origin - upper.origin).normalized(), (elbow - upper.origin).normalized())) * upper.basis
	lower.basis = Basis(Quaternion((hand.origin - lower.origin).normalized(), (goal - elbow).normalized())) * lower.basis
	lower.origin = elbow
	hand.origin = elbow + (goal - elbow).normalized() * short
	skeleton.set_bone_global_pose(_ids[&"upperarm" + end], upper)
	skeleton.set_bone_global_pose(_ids[&"lowerarm" + end], lower)
	skeleton.set_bone_global_pose(_ids[&"hand" + end], hand)

func _sit_in_tub(skeleton: Skeleton3D, world: Transform3D) -> void:
	var place := tub_place()
	var goals: Dictionary[StringName, Transform3D] = {}
	var back := place * Vector3(0.0, 0.0, RIM)
	var lean := Transform3D(Basis(place.basis.x, maxf(open, GAP_FOR_HANDS * smoothstep(0.0, 0.2, grip)) + 0.09 * _rattle * sin(_clock * 55.0)), back) * Transform3D(Basis.IDENTITY, -back)
	var tub := lean * Transform3D(Basis(-place.basis.x, Vector3.UP, -place.basis.z), place.origin + Vector3.UP * (SIT + hop))
	var heart := Transform3D(place.basis * Basis.from_scale(Vector3.ONE * TINY), place * Vector3(0.0, 0.35, 0.3))
	for bone: StringName in [&"hips", &"spine", &"upperleg.l", &"upperleg.r", &"upperarm.l", &"upperarm.r"]:
		goals[bone] = heart
	var ahead := (-place.basis.z + Vector3.UP * (0.1 + 0.05 * sin(_clock * 2.2))).normalized()
	var over := place.basis.x.cross(ahead)
	var head := Basis(ahead.cross(over), ahead, over)
	var at := place * Vector3(0.0, HEAD_HIGH + 0.09 * peek + hop + 0.012 * sin(_clock * 3.0), lerpf(HEAD_BACK, -HEAD_OUT, peek))
	goals[&"neck"] = Transform3D(head * Basis.from_scale(Vector3.ONE * NECK_SIZE), at - ahead * 0.36)
	goals[&"chest"] = Transform3D(head * Basis.from_scale(Vector3.ONE * CHEST_SIZE), place * Vector3(0.0, 0.36 + hop, 0.35))
	goals[&"head"] = Transform3D(head * Basis.from_scale(Vector3.ONE * HEAD_SIZE), at)
	goals[&"tub"] = tub
	for side in 2:
		var end := SIDES[side]
		var share := hand_share(side)
		var way := -1.0 if side == 0 else 1.0
		var hold := tub * _rim_hold(side)
		var out := place.basis * Vector3(way * sin(HANDS_APART), 0.0, -cos(HANDS_APART))
		var slid := smoothstep(0.0, SLIDES_BY, share)
		var flat := Transform3D(Basis(Vector3.UP * way, out, (Vector3.UP * way).cross(out)), place.origin + out * lerpf(0.2, HOLD_OUT + 0.12, slid) + Vector3.UP * 0.14)
		var hand := flat.interpolate_with(hold, smoothstep(GRIPS_FROM, 1.0, share))
		var elbow := place * Vector3(way * ELBOW.x, ELBOW.y, ELBOW.z)
		var arm := (hand.origin - elbow).normalized()
		var across := arm.cross(hand.basis.x).normalized()
		var size := Vector3.ONE * lerpf(TINY, 1.0, smoothstep(0.0, 0.15, share))
		var shoulder := place * Vector3(way * SHOULDER.x, SHOULDER.y, SHOULDER.z)
		var above := (elbow - shoulder).normalized()
		var beside := above.cross(hand.basis.x).normalized()
		if share > 0.0:
			goals[&"upperarm" + end] = Transform3D(Basis(above.cross(beside), above, beside) * Basis.from_scale(size * shoulder.distance_to(elbow) / UPPER_ARM), shoulder)
		goals[&"lowerarm" + end] = Transform3D(Basis(arm.cross(across), arm, across) * Basis.from_scale(size), hand.origin - arm * FOREARM) if share > 0.0 else heart
		goals[&"hand" + end] = Transform3D(hand.basis * Basis.from_scale(size), hand.origin) if share > 0.0 else heart
	var to_skeleton := world.affine_inverse()
	var clip: Dictionary[StringName, Transform3D] = {}
	for bone in SEATED:
		clip[bone] = skeleton.get_bone_global_pose(_ids[bone])
	for bone in SEATED:
		var goal := to_skeleton * goals[bone]
		skeleton.set_bone_global_pose(_ids[bone], goal if inside >= 1.0 else clip[bone].interpolate_with(goal, inside))
	var jaw := skeleton.get_bone_rest(_ids[&"jaw"])
	jaw.basis *= Basis(Vector3.RIGHT, AJAR + GAPE * peek)
	skeleton.set_bone_pose(_ids[&"jaw"], skeleton.get_bone_pose(_ids[&"jaw"]).interpolate_with(jaw, inside))
	if grip > 0.0:
		for side in 2:
			var share := hand_share(side)
			var held := smoothstep(GRIPS_FROM, 1.0, share)
			var feels := 0.3 * (1.0 - held) * pow(sin(share * 11.0), 2.0) - 0.06 * held * pow(maxf(sin(_clock * 3.4 + side * 2.2), 0.0), 2.0)
			_curl(skeleton, side, held, feels, 1.0)

func _curl(skeleton: Skeleton3D, side: int, held: float, more: float, share: float) -> void:
	for i in 2:
		var bone := _ids[StringName("finger%d" % (i + 1)) + SIDES[side]]
		var bent := skeleton.get_bone_rest(bone)
		bent.basis *= Basis(Vector3.BACK, (1.0 if side == 0 else -1.0) * (HOOKS[i] * held + more))
		skeleton.set_bone_pose(bone, skeleton.get_bone_pose(bone).interpolate_with(bent, share))

func hand_share(side: int) -> float:
	return clampf(grip * 1.6 - 0.6 * side, 0.0, 1.0)

func _rim_hold(side: int) -> Transform3D:
	var way := 1.0 if side == 0 else -1.0
	var out := Vector3(way * sin(HANDS_APART), 0.0, cos(HANDS_APART))
	var across := Vector3.UP * -way
	return Transform3D(Basis(across, out, across.cross(out)), out * HOLD_OUT + Vector3.DOWN * HOLD_LOW)

func _hold_rim(skeleton: Skeleton3D, share: float) -> void:
	if share <= 0.0:
		return
	var tub := skeleton.get_bone_global_pose(_ids[&"tub"])
	for side in 2:
		var end := SIDES[side]
		var upper := skeleton.get_bone_global_pose(_ids[&"upperarm" + end])
		var lower := skeleton.get_bone_global_pose(_ids[&"lowerarm" + end])
		var hand := skeleton.get_bone_global_pose(_ids[&"hand" + end]).orthonormalized().interpolate_with(tub * _rim_hold(side), share)
		var line := hand.origin - upper.origin
		var span := maxf(line.length(), 0.05)
		var along := line / span
		var size := maxf(span * ARM_SLACK / (UPPER_ARM + FOREARM), SHORTEST_ARM)
		var long := UPPER_ARM * size
		var part := (long * long - pow(FOREARM * size, 2.0) + span * span) / (2.0 * span)
		var bend := tub.basis.x * (0.5 if side == 0 else -0.5) - tub.basis.y
		bend = (bend - along * bend.dot(along)).normalized()
		var elbow := upper.origin + along * part + bend * sqrt(maxf(long * long - part * part, 0.0))
		var thick := Basis.from_scale(Vector3.ONE * size)
		var solved := share * smoothstep(0.0, 0.25, 1.0 - inside)
		var way := (elbow - upper.origin).normalized()
		upper = upper.interpolate_with(Transform3D(Basis(Quaternion(upper.basis.y.normalized(), way)) * upper.basis.orthonormalized() * thick, upper.origin), solved)
		way = (hand.origin - elbow).normalized()
		lower = lower.interpolate_with(Transform3D(Basis(Quaternion(lower.basis.y.normalized(), way)) * lower.basis.orthonormalized() * thick, elbow), solved)
		skeleton.set_bone_global_pose(_ids[&"upperarm" + end], upper)
		skeleton.set_bone_global_pose(_ids[&"lowerarm" + end], lower)
		skeleton.set_bone_global_pose(_ids[&"hand" + end], hand)
		_curl(skeleton, side, 1.0, 0.0, share)
