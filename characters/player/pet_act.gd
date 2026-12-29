## The hero strokes an animal. He stands still until it is over, the player keeps his camera
extends HandAct

signal arrived

const PetPose := preload("res://characters/player/pet_pose.gd")
const STANDS: Array[float] = [0.46, 0.52, 0.58, 0.64, 0.7]
const SIDES: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0, 100.0, -100.0, 130.0, -130.0]
const TURN_COST := 0.0015
const BLOCKED_COST := 0.3
const SIDE_COST := 0.25
const OUT_OF_REACH := 0.66
const HEADROOM := 0.12
const WALK := 2.4
const LONGEST_WAY := 0.9
const THERE := 0.03

var _at := Vector3.ZERO
var _target := Vector3.ZERO
var _way_left := LONGEST_WAY


static func begin(who: Player, fur: PetPose.Fur, at: Vector3, best: Vector3) -> Node:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act._at = at
	act._clip = Animation.new()
	act._clip.length = PetPose.LENGTH
	act._lock = PetPose.LENGTH
	act.set(&"clip_name", &"pet")
	act._target = _free_spot(who, at, best)
	act._yaw = who.yaw_toward(at + who.global_position - act._target)
	who.add_child(act)
	act._set_out()
	(act._pose as PetPose).fur = fur
	who.free_look = true
	return act


## Nearest place beside the animal where he fits, his own if there is none
static func _free_spot(who: Player, at: Vector3, wanted: Vector3) -> Vector3:
	var gap := (who.global_position - at) * Vector3(1.0, 0.0, 1.0)
	var best := who.global_position
	var least := INF
	for away in STANDS:
		for turn in SIDES:
			var way := gap.normalized().rotated(Vector3.UP, deg_to_rad(turn))
			var cost := away + absf(turn) * TURN_COST - way.dot(wanted) * SIDE_COST
			var spot := Vector3(at.x, who.global_position.y, at.z) + way * away
			if cost >= least or who.test_move(Transform3D(who.global_basis, spot + Vector3.UP * HEADROOM), Vector3.ZERO):
				continue
			if who.test_move(Transform3D(who.global_basis, who.global_position + Vector3.UP * HEADROOM), spot - who.global_position):
				cost += BLOCKED_COST
			if cost < least:
				best = spot
				least = cost
	return best


func _set_out() -> void:
	super()
	_pose.free()
	_pose = PetPose.new()
	_pose.clip = _clip
	_pose.influence = 0.0
	player.get_node(^"Armature/Skeleton3D").add_child(_pose)


func _physics_process(delta: float) -> void:
	super(delta)
	if _part != Part.PLAY or _way_left <= 0.0:
		return
	var gap := (_target - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_way_left -= delta
	if gap.length() > THERE and _way_left > 0.0:
		_push(gap.limit_length(WALK * delta) / delta)
		return
	_way_left = 0.0
	_push(Vector3.ZERO)
	if ((player.global_position - _at) * Vector3(1.0, 0.0, 1.0)).length() > OUT_OF_REACH:
		stop()
	else:
		arrived.emit()


func _process(delta: float) -> void:
	if _way_left > 0.0:
		return
	super(delta)
	if is_instance_valid(_pose):
		_eyes((_pose as PetPose).smile)


func _eyes(shut: float) -> void:
	player.get_node(^"Armature/Skeleton3D/LeafHair").shut = shut * 0.7


func _unlock() -> void:
	player.free_look = false
	super()


func _exit_tree() -> void:
	super()
	if is_instance_valid(player):
		_eyes(0.0)
