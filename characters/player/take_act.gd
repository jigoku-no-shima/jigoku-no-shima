## The hero takes something out of another's hands. A long way to them is walked first
extends HandAct

signal arrived
signal hands_free

const TAKES := preload("res://ui/ending/lantern_give.res")
const Hands := preload("res://characters/npcs/lantern_hands.gd")
const STEP := 0.42
const WALK_SPEED := 2.1
const LONGEST_WAY := 1.0
const THERE := 0.05

var _target := Vector3.INF
var _way_left := 0.0
var waits := false
var holds := false


static func begin(who: Player, clip_name: StringName, look_at: Vector3) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act._clip = TAKES.get_animation(clip_name)
	act.clip_name = clip_name
	act._lock = act.mark(&"free")
	act._yaw = who.yaw_toward(look_at)
	who.add_child(act)
	act._set_out()
	return act


func hands() -> Hands:
	return _pose as Hands


func step(way: Vector3) -> void:
	_slide = way
	_slide_seconds = STEP
	_slide_left = STEP


func walk_to(spot: Vector3) -> void:
	_target = spot
	_way_left = LONGEST_WAY


func is_walking() -> bool:
	return waits or _target != Vector3.INF


func _set_out() -> void:
	super()
	_pose.free()
	_pose = Hands.new()
	_pose.clip = _clip
	_pose.influence = 0.0
	player.get_node(^"Armature/Skeleton3D").add_child(_pose)


func _process(delta: float) -> void:
	if not is_walking() and not holds:
		super(delta)


func _physics_process(delta: float) -> void:
	super(delta)
	if _part != Part.PLAY or not is_walking():
		return
	if waits:
		_push(Vector3.ZERO)
		return
	var gap := (_target - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_way_left -= delta
	if gap.length() > THERE and _way_left > 0.0:
		_push(gap.limit_length(WALK_SPEED * delta) / delta)
		return
	_target = Vector3.INF
	_push(Vector3.ZERO)
	arrived.emit()


func _unlock() -> void:
	if _locked:
		super()
		hands_free.emit()
