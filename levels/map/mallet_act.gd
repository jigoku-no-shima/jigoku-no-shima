## The hero walks up to the mallet, puts a foot on it, pulls it out of the floor and swings it onto his shoulder
extends "res://levels/map/secrets/act.gd"

const LiftPose := preload("res://characters/player/lift_pose.gd")
const CLOSES: Array[float] = [0.56, 0.46]
const WALK := 2.3
const LENS := 42.0
const ROUND := 0.62
const CORNER := 0.14
const LONGEST_WAY := 2.4
const FARTHEST := 3.0
const SLIP := 9.0
const SLIP_SECONDS := 0.5
const MOST_ASIDE := deg_to_rad(6.0)

var _way: Array[Vector3] = []
var _hands: Node


static func lift(spot: Node3D, who: Player, model: Node3D, front: float, handle: Vector3, away: float, floor_height: float) -> Node:
	var act := new()
	act.player = who
	act.clip_name = &"mallet"
	act._clip = Animation.new()
	act._clip.length = LiftPose.WHOLE
	act._hands = who.get_node(^"Armature/Skeleton3D/Hands")
	act._plan(front, handle, away, floor_height)
	spot.add_child(act)
	act._begin(60.0, 2.1, 0.8, Vector3(0.12, 0.5, -0.12))
	var pose := LiftPose.new()
	pose.clip = act._clip
	pose.influence = 0.0
	pose.mallet = model
	pose.grip = who.equipment.weapon_grip
	pose.armature = who.armature
	pose.hands = act._hands
	act._pose.queue_free()
	act._pose = pose
	who.get_node(^"Armature/Skeleton3D").add_child(pose)
	act._hands.sides = {"l": &"cup", "r": &"cup"}
	return act


func beat(when: float, what: Callable) -> void:
	_beats.append([when, what])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Always from the front, where there is room for the swing. From behind he walks round on the open side
func _plan(front: float, handle: Vector3, away: float, floor_height: float) -> void:
	var from := (player.global_position - handle) * Vector3(1.0, 0.0, 1.0)
	var angle := angle_difference(front, atan2(from.x, from.z)) if from.length() > 0.05 else 0.0
	var goal := clampf(angle, -MOST_ASIDE, MOST_ASIDE)
	if angle < deg_to_rad(-110.0):
		angle += TAU
		goal = MOST_ASIDE
	var stand := handle + Vector3.BACK.rotated(Vector3.UP, front + goal) * away
	_stand = Vector3(stand.x, floor_height, stand.z)
	_yaw = atan2(stand.x - handle.x, stand.z - handle.z)
	var steps := ceili(absf(angle - goal) / deg_to_rad(40.0))
	for i in range(1, steps):
		_way.append(handle + Vector3.BACK.rotated(Vector3.UP, front + lerpf(angle, goal, float(i) / steps)) * ROUND)
	_way.append(_stand)
	if from.length() > FARTHEST:
		player.global_position = _stand


## On his right, the open side of the room
func _frame_shot(side: float, away: float, up: float, look: Vector3) -> void:
	var turn := Basis(Vector3.UP, _yaw)
	var focus := _stand + turn * look
	var arm := turn * Vector3(sin(deg_to_rad(side)) * away, up, cos(deg_to_rad(side)) * away)
	_side = turn.x
	_shot = Transform3D(Basis.looking_at(-arm), focus + arm * _free_part(focus, arm))
	_shot_fov = LENS


func _physics_process(delta: float) -> void:
	if _part != Part.WALK:
		super(delta)
		return
	_keep_safe()
	_walked += delta
	var gap := (_way[0] - player.global_position) * Vector3(1.0, 0.0, 1.0)
	if _way.size() > 1 and gap.length() < CORNER:
		_way.pop_front()
		return
	var last := _way.size() == 1
	var facing := _yaw if last and gap.length() < 0.3 else atan2(-gap.x, -gap.z)
	player.armature.rotation.y = rotate_toward(player.armature.rotation.y, facing, delta * 9.0)
	if _walked > LONGEST_WAY:
		_push(Vector3.ZERO)
		gap = (_stand - player.global_position) * Vector3(1.0, 0.0, 1.0)
		player.global_position += gap * (minf(delta * SLIP, 1.0) if _walked < LONGEST_WAY + SLIP_SECONDS else 1.0)
		player.armature.rotation.y = rotate_toward(player.armature.rotation.y, _yaw, delta * 9.0)
		last = true
	elif gap.length() > CLOSE_ENOUGH:
		_push(gap.limit_length(WALK * delta) / delta)
		return
	else:
		_push(Vector3.ZERO)
	if last and (player.is_on_floor() or _walked > LONGEST_WAY * 2.0) and gap.length() <= CLOSE_ENOUGH and absf(angle_difference(player.armature.rotation.y, _yaw)) < 0.02:
		player.velocity *= Vector3.UP
		(_pose as LiftPose).start()
		_part = Part.PLAY


func _process(delta: float) -> void:
	super(delta)
	if _part != Part.PLAY:
		return
	_pose.influence = 1.0
	for i in 2:
		if time >= CLOSES[i]:
			_hands.sides.erase(["l", "r"][i])
	if time >= LiftPose.FREE:
		_hands.doing = &"mallet_held"


func _finish(whole: bool) -> void:
	_hands.sides = {}
	(_pose as LiftPose).leads = false
	super(whole)
	if whole:
		_hands._choose()
		_hands.settle()
