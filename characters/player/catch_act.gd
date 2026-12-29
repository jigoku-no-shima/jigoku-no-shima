## The hero takes something that comes down to him on both open palms, from below, as in a prayer.
## Whoever starts it moves its clock with show_at() and says with offer() where the thing lies
extends HandAct

const CATCHES := preload("res://characters/player/clips/catch_acts.res")
const TwoHands := preload("res://characters/player/two_hands.gd")
const TAKE := &"receive"
const WHOLE_SCENE := 1000.0
const PALMS_APART := 0.046
const RAISES := 0.8
const RAISED := 0.25

var _hands: TwoHands


static func begin(who: Player, look_at: Vector3) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act._clip = CATCHES.get_animation(TAKE)
	act.clip_name = TAKE
	act._lock = WHOLE_SCENE
	act._in_talk = true
	act._yaw = who.yaw_toward(look_at)
	who.add_child(act)
	act._set_out()
	who.armature.rotation.y = act._yaw
	act.set_process(false)
	act.set_physics_process(false)
	act.show_at(0.0)
	return act


func _set_out() -> void:
	super()
	_hands = TwoHands.new()
	_hands.deepest = 0.0
	player.get_node(^"Armature/Skeleton3D").add_child(_hands)


func show_at(moment: float) -> void:
	_pose.influence = 1.0
	_pose.time = clampf(moment, 0.0, _clip.length)
	var caught := mark(&"catch")
	_hands.share = smoothstep(caught - RAISES, caught - RAISED, moment)


func offer(middle: Vector3, up: Vector3, heights: Array[float]) -> void:
	var right := forward().cross(Vector3.UP)
	for i in 2:
		_hands.palms[i] = middle + right * PALMS_APART * (-1.0 if i == 0 else 1.0) + up * heights[i]
		_hands.outs[i] = -up
		_hands.fingers[i] = up.cross(right)


func _finish(whole: bool) -> void:
	super(whole)
	create_tween().tween_property(_hands, ^"share", 0.0, STOPPED_FADE)


func _exit_tree() -> void:
	super()
	if is_instance_valid(_hands):
		_hands.queue_free()
