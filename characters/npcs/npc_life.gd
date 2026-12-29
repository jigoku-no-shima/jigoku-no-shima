class_name NpcLife
extends NpcTurnSteps

const SEEN_FROM := 20.0
const ALONG := 7.0
const MOST_LOOK := Vector2(0.28, 0.85)
const SWAY := 0.085
const SINK := 0.03
const ROLL := deg_to_rad(2.6)
const TWIST := deg_to_rad(3.5)
const AT_WORK := 0.3
const SMALL_MOVES: Array[StringName] = [&"nod", &"shrug", &"chest", &"explain"]

var _amount := 0.0
var _side := 1.0
var _shift := 0.0
var _shift_speed := 0.0
var _shift_in := 2.0
var _look := Vector2.ZERO
var _look_goal := Vector2.ZERO
var _look_in := 1.0
var _look_at: Node3D
var _heed := 0.0
var _move_in := 10.0
var _leg := 0.35
var _work: Node


func _ready() -> void:
	super._ready()
	var skeleton := get_skeleton()
	_bones["body"] = skeleton.find_bone("body")
	_bones["head"] = skeleton.find_bone("head")
	_leg = skeleton.get_bone_global_rest(_bones["upperleg.l"]).origin.distance_to(skeleton.get_bone_global_rest(_bones["foot.l"]).origin)
	_work = npc.get_node_or_null(^"Work")
	_side = 1.0 if randf() < 0.5 else -1.0
	_shift_in = randf_range(0.5, 5.0)
	_look_in = randf_range(0.5, 4.0)
	_move_in = randf_range(6.0, 20.0)


func is_at_ease() -> bool:
	var escort := npc as EscortNPC
	return not npc.is_talking() and npc.turn_speed() == 0.0 and Vector2(npc.velocity.x, npc.velocity.z).length() < WALKS and not (escort != null and escort.is_crying())


func _process_modification_with_delta(delta: float) -> void:
	if npc.distance_to_player() > SEEN_FROM:
		_amount = 0.0
		return
	var busy: bool = _work != null and _work.is_working()
	var wanted := 0.0 if not is_at_ease() else (AT_WORK if busy else 1.0)
	_amount = lerpf(_amount, wanted, 1.0 - exp(-5.0 * delta))
	_heed = lerpf(_heed, 0.0 if npc.is_watching() or not is_at_ease() else (0.6 if busy else 1.0), 1.0 - exp(-4.0 * delta))
	_choose(delta, busy)
	if _amount > 0.01:
		_stand_on_one_leg(delta)
	if _heed > 0.01:
		_turn_head(delta)


func _choose(delta: float, busy: bool) -> void:
	_shift_in -= delta
	if _shift_in < 0.0:
		_shift_in = randf_range(4.0, 9.5)
		_side = -_side * randf_range(0.65, 1.0) / absf(_side)
	_look_in -= delta
	if _look_in < 0.0:
		_look_in = randf_range(1.6, 4.5)
		_look_at = _somebody() if randf() < 0.6 else null
		_look_goal = Vector2(randf_range(-0.1, 0.12), randf_range(-0.6, 0.6)) if _look_at == null and randf() < 0.7 else Vector2.ZERO
	_move_in -= delta
	if _move_in < 0.0:
		_move_in = randf_range(14.0, 30.0)
		if not busy and is_at_ease() and npc.gestures != null and npc.gestures.playing == &"" and _somebody() != null:
			npc.gestures._queue.append({"move": SMALL_MOVES.pick_random(), "at": npc.gestures._clock})


func _somebody() -> Node3D:
	var near: Array[Node3D] = []
	for other: Node3D in get_tree().get_nodes_in_group(NPC.GROUP) + get_tree().get_nodes_in_group(&"player"):
		if other != npc and other.global_position.distance_to(npc.global_position) < ALONG:
			near.append(other)
	return null if near.is_empty() else near.pick_random()


func _stand_on_one_leg(delta: float) -> void:
	_shift_speed += ((_side - _shift) * 9.0 - _shift_speed * 5.4) * delta
	_shift += _shift_speed * delta
	var skeleton := get_skeleton()
	var feet: Dictionary[String, Transform3D] = {}
	for side in SIDES:
		feet[side] = skeleton.get_bone_global_pose(_bones["foot." + side])
	var lean := _shift * _amount
	var pose := skeleton.get_bone_global_pose(_bones["body"])
	pose.origin += Vector3(lean * SWAY * _leg, -absf(lean) * SINK * _leg, 0.0)
	pose.basis = Basis.from_euler(Vector3(0.0, -lean * TWIST, lean * ROLL)) * pose.basis
	skeleton.set_bone_global_pose(_bones["body"], pose)
	for side in SIDES:
		_pose_leg(side, feet[side])
	var head := skeleton.get_bone_global_pose(_bones["head"])
	head.basis = Basis.from_euler(Vector3(0.0, lean * TWIST, -lean * ROLL * 1.5)) * head.basis
	skeleton.set_bone_global_pose(_bones["head"], head)


func _turn_head(delta: float) -> void:
	var skeleton := get_skeleton()
	var head := skeleton.get_bone_global_pose(_bones["head"])
	if is_instance_valid(_look_at):
		var to := skeleton.global_transform.affine_inverse() * (_look_at.global_position + Vector3.UP * 0.75) - head.origin
		_look_goal = Vector2(-atan2(to.y, Vector2(to.x, to.z).length()), atan2(to.x, to.z))
		if absf(_look_goal.y) > 1.7:
			_look_goal = Vector2.ZERO
			_look_at = null
	var goal := Vector2(clampf(_look_goal.x, -MOST_LOOK.x, MOST_LOOK.x), clampf(_look_goal.y, -MOST_LOOK.y, MOST_LOOK.y))
	_look = _look.lerp(goal, 1.0 - exp(-4.5 * delta))
	head.basis = Basis.from_euler(Vector3(_look.x, _look.y, 0.0) * _heed) * head.basis
	skeleton.set_bone_global_pose(_bones["head"], head)
