class_name HandAct
extends "res://levels/map/secrets/act.gd"

const ACTS := preload("res://characters/player/clips/hand_acts.res")
const TURN_SPEED := 12.0
const TURN_SECONDS := 0.35
const STEP_SECONDS := 0.24
const LONGEST_STEP := 0.9
const TO_HAND_SECONDS := 0.12
const THING_LIFT := 0.05
const QUIET_STATES: Array[StringName] = [&"Idle", &"Talk"]

var _lock := 0.0
var _locked := false
var _in_talk := false
var _thing: Node3D
var _thing_from := Vector3.ZERO
var _thing_time := 0.0
var _both_hands := false


## Lays a short clip over the hero. For lock seconds he cannot walk off and boxes wait, then moving ends it.
## in_talk keeps it running while a talk pauses the game
static func quick(who: Player, clip_name: StringName, look_at: Vector3, lock := 0.0, in_talk := false) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := HandAct.new()
	act.player = who
	act._clip = ACTS.get_animation(clip_name)
	act.clip_name = clip_name
	act._lock = lock
	act._in_talk = in_talk
	var way := look_at - who.global_position
	act._yaw = who.armature.rotation.y if Vector2(way.x, way.z).length() < 0.05 else atan2(-way.x, -way.z)
	who.add_child(act)
	act._set_out()
	return act


static func shown_faces(mesh: MeshInstance3D) -> PackedVector3Array:
	var shown := mesh.mesh
	if shown != null and mesh.skin != null:
		var bones := mesh.get_skin_reference()
		shown = mesh.bake_mesh_from_current_skeleton_pose() if bones != null and bones.get_skeleton().is_valid() else null
	return mesh.global_transform * shown.get_faces() if shown != null else PackedVector3Array()


func mark(which: StringName) -> float:
	return _clip.get_marker_time(which)


func approach(spot: Vector3) -> void:
	var gap := (spot - player.global_position) * Vector3(1.0, 0.0, 1.0)
	if gap.length() > LONGEST_STEP:
		return
	_slide = gap
	_slide_seconds = STEP_SECONDS
	_slide_left = STEP_SECONDS


func hold(model: Node3D, from := Vector3.INF, both_hands := false) -> void:
	_drop_thing()
	_thing = model
	_thing_from = from
	_thing_time = 0.0
	_both_hands = both_hands
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	_carry(0.0)


func let_go_of_thing() -> Node3D:
	var thing := _thing
	_thing = null
	return thing


func _set_out() -> void:
	process_priority = 900
	_part = Part.PLAY
	player.stats.damaged.connect(_on_hurt)
	_show_held(false)
	_pose = ClipPose.new()
	_pose.clip = _clip
	_pose.influence = 0.0
	var skeleton := player.get_node(^"Armature/Skeleton3D")
	skeleton.add_child(_pose)
	if _in_talk:
		process_mode = Node.PROCESS_MODE_ALWAYS
		skeleton.process_mode = Node.PROCESS_MODE_ALWAYS
	if _lock > 0.0:
		_locked = true
		player.enter_dialogue()
		player.lock_on.release()


func _physics_process(delta: float) -> void:
	_keep_safe()
	if _part != Part.PLAY:
		return
	if _slide_left > 0.0:
		_push(_slide * 2.0 * _slide_left / _slide_seconds / _slide_seconds)
		_slide_left -= delta
	if time < TURN_SECONDS:
		player.armature.rotation.y = rotate_toward(player.armature.rotation.y, _yaw, delta * TURN_SPEED)


func _process(delta: float) -> void:
	super(delta)
	if _part != Part.PLAY:
		return
	_carry(delta)
	if _locked and time >= _lock:
		_unlock()
	elif not _locked and not _in_talk and (player.get_move_direction() != Vector3.ZERO or player.state_machine.current_state.name not in QUIET_STATES):
		stop()


func _move_camera(_delta: float) -> void:
	pass


func _carry(delta: float) -> void:
	if not is_instance_valid(_thing):
		return
	_thing_time += delta
	var spot := (hand() + hand(true)) * 0.5 if _both_hands else hand()
	spot += Vector3.UP * THING_LIFT
	if _thing_from != Vector3.INF:
		spot = _thing_from.lerp(spot, smoothstep(0.0, TO_HAND_SECONDS, _thing_time))
	_thing.global_position = spot


func _drop_thing() -> void:
	if is_instance_valid(_thing):
		_thing.queue_free()
	_thing = null


func _unlock() -> void:
	if not _locked:
		return
	_locked = false
	player.exit_dialogue()
	player.get_node(^"InteractionArea")._update_prompt()


func _finish(whole: bool) -> void:
	_part = Part.OVER
	_beats.clear()
	_drop_thing()
	player.stats.damaged.disconnect(_on_hurt)
	_show_held(true)
	_unlock()
	ended.emit(whole)
	if whole:
		queue_free()
		return
	var fade := create_tween()
	fade.tween_property(_pose, ^"influence", 0.0, STOPPED_FADE)
	fade.tween_callback(queue_free)


func _exit_tree() -> void:
	super()
	if _in_talk and is_instance_valid(player):
		player.get_node(^"Armature/Skeleton3D").process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_camera) and _camera.get_parent() == null:
		_camera.free()
