extends Node

signal ended(whole: bool)

const CLIPS := preload("res://characters/player/clips/secret_acts.res")
const ClipPose := preload("res://levels/map/secrets/clip_pose.gd")
const PACE := 1.9
const CLOSE_ENOUGH := 0.03
const LONGEST_WALK := 1.6
const TOO_FAR := 0.2
const FADE_IN := 0.14
const FADE_OUT := 0.22
const STOPPED_FADE := 0.12
const CAMERA_IN := 0.75
const CAMERA_OUT := 0.6
const STOPPED_CAMERA := 0.25
const CAMERA_BALL := 0.18
const REACH := 40.0
const SPARED := 0.3

enum Part { WALK, PLAY, OVER }

var player: Player
var time := 0.0
var pace := 1.0
var clip_name := &""

var _clip: Animation
var _pose: ClipPose
var _camera := Camera3D.new()
var _beats: Array = []
var _part := Part.WALK
var _stand: Vector3
var _yaw := 0.0
var _walked := 0.0
var _shot: Transform3D
var _shot_fov := 0.0
var _side: Vector3
var _share := 0.0
var _share_from := 0.0
var _share_time := 0.0
var _shake := 0.0
var _punch := 0.0
var _slide: Vector3
var _slide_left := 0.0
var _slide_seconds := 1.0
var _spares := false
var _put_away: Array = []


static func start(owner_node: Node3D, who: Player, clip_name: StringName, stand: Vector3, face: Vector3, side: float, away: float, up: float, look: Vector3) -> Node:
	var act: Node = load("res://levels/map/secrets/act.gd").new()
	act.player = who
	act._clip = CLIPS.get_animation(clip_name)
	act.clip_name = clip_name
	act._stand = Vector3(stand.x, who.global_position.y, stand.z)
	act._yaw = atan2(-face.x, -face.z)
	owner_node.add_child(act)
	act._begin(side, away, up, look)
	return act


func at(mark: StringName, call: Callable) -> void:
	_beats.append([_clip.get_marker_time(mark), call])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func after(mark: StringName, seconds: float, call: Callable) -> void:
	_beats.append([_clip.get_marker_time(mark) + seconds, call])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func hand(left := false) -> Vector3:
	return (player.equipment.left_hand if left else player.equipment.right_hand).global_position


func forward() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func shot_side() -> Vector3:
	return _side


func kick(strength: float) -> void:
	_shake = strength
	_punch = strength


func step_back(meters: float, seconds: float) -> void:
	_slide = -forward() * meters
	_slide_seconds = seconds
	_slide_left = seconds


static func sound(parent: Node, stream: AudioStream, spot: Vector3, pitch := 1.0) -> void:
	if stream == null:
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.bus = &"SFX"
	speaker.pitch_scale = pitch
	speaker.max_distance = REACH
	parent.add_child(speaker)
	speaker.global_position = spot
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


func spare() -> void:
	_spares = true
	_keep_safe()


func _keep_safe() -> void:
	if _spares and _part != Part.OVER:
		player.hurtbox.spare(SPARED)


func stop() -> void:
	if _part == Part.OVER:
		return
	_finish(false)


func _begin(side: float, away: float, up: float, look: Vector3) -> void:
	process_physics_priority = -100
	process_priority = 900
	if player.is_holding():
		player.drop_held_item()
	player.enter_dialogue()
	player.lock_on.release()
	player.stats.damaged.connect(_on_hurt)
	_show_held(false)
	_pose = ClipPose.new()
	_pose.clip = _clip
	_pose.influence = 0.0
	player.get_node(^"Armature/Skeleton3D").add_child(_pose)
	_frame_shot(side, away, up, look)
	add_child(_camera)
	_copy_lens()
	_camera.global_transform = _eye()
	_camera.current = true


func _physics_process(delta: float) -> void:
	_keep_safe()
	if _slide_left > 0.0:
		_push(_slide * 2.0 * _slide_left / _slide_seconds / _slide_seconds)
		_slide_left -= delta
	if _part != Part.WALK:
		return
	var gap := _stand - player.global_position
	gap.y = 0.0
	_walked += delta
	player.armature.rotation.y = rotate_toward(player.armature.rotation.y, _yaw, delta * 9.0)
	var turned := absf(angle_difference(player.armature.rotation.y, _yaw)) < 0.06
	if gap.length() <= CLOSE_ENOUGH and turned or _walked > LONGEST_WALK:
		if gap.length() > TOO_FAR:
			_finish(false)
		else:
			_part = Part.PLAY
			_push(Vector3.ZERO)
		return
	_push(gap.limit_length(PACE * delta) / delta)


func _push(speed: Vector3) -> void:
	player.velocity.x = speed.x / (1.0 - Player.LERP_VAL)
	player.velocity.z = speed.z / (1.0 - Player.LERP_VAL)


func _process(delta: float) -> void:
	if _part == Part.PLAY:
		time += delta * pace
		_pose.time = minf(time, _clip.length)
		_pose.influence = minf(time / FADE_IN, 1.0) * clampf((_clip.length - time) / FADE_OUT, 0.0, 1.0)
		while _part == Part.PLAY and not _beats.is_empty() and _beats[0][0] <= time:
			(_beats.pop_front()[1] as Callable).call()
	_move_camera(delta)
	if _part == Part.PLAY and time >= _clip.length:
		_finish(true)


func _move_camera(delta: float) -> void:
	if _part == Part.OVER:
		_share_time += delta
		_share = _share_from * (1.0 - smoothstep(0.0, STOPPED_CAMERA, _share_time))
	else:
		var inward := smoothstep(0.0, CAMERA_IN, time + _walked)
		var outward := smoothstep(_clip.length - CAMERA_OUT, _clip.length, time)
		_share = inward * (1.0 - outward)
	_shake = move_toward(_shake, 0.0, delta * 2.6)
	_punch = lerpf(_punch, 0.0, 1.0 - exp(-7.0 * delta))
	var eye := _eye()
	var turn := eye.basis.get_rotation_quaternion().slerp(_shot.basis.get_rotation_quaternion(), _share)
	var jolt := _shake * _shake * 0.05
	_camera.global_transform = Transform3D(Basis(turn) * Basis.from_euler(Vector3(randf_range(-jolt, jolt), randf_range(-jolt, jolt), randf_range(-jolt, jolt) * 0.6)), eye.origin.lerp(_shot.origin, _share))
	_camera.fov = lerpf(player.camera.fov, _shot_fov, _share) + _punch * 6.0
	if _part == Part.OVER and _share_time >= STOPPED_CAMERA:
		_let_go()


func _eye() -> Transform3D:
	var from := player.camera.global_transform.orthonormalized()
	from.origin += from.basis.x * player.camera.h_offset + from.basis.y * player.camera.v_offset
	return from


func _copy_lens() -> void:
	var lens := player.camera
	_camera.near = lens.near
	_camera.far = lens.far
	_camera.fov = lens.fov
	_camera.keep_aspect = lens.keep_aspect
	_camera.cull_mask = lens.cull_mask
	_camera.environment = lens.environment
	_camera.attributes = lens.attributes


func _frame_shot(side: float, away: float, up: float, look: Vector3) -> void:
	var turn := Basis(Vector3.UP, _yaw)
	var focus := _stand + turn * look
	var eye := _eye().origin
	var best := -INF
	for way: float in [1.0, -1.0]:
		var arm := turn * Vector3(sin(deg_to_rad(side * way)) * away, up, cos(deg_to_rad(side * way)) * away)
		var free := _free_part(focus, arm)
		var spot := focus + arm * free
		var score := free * 4.0 - eye.distance_to(spot)
		if score > best:
			best = score
			_side = turn * Vector3(way, 0.0, 0.0)
			_shot = Transform3D(Basis.looking_at(focus - spot), spot)
	_shot_fov = minf(player.camera.fov, 62.0)


func _free_part(from: Vector3, arm: Vector3) -> float:
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_BALL
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = player.spring_arm.collision_mask
	query.transform.origin = from + Vector3.UP * 0.25
	query.motion = arm
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.cast_motion(query)[0]


func _show_held(on: bool) -> void:
	player.get_node(^"Armature/Skeleton3D/Hands").doing = &"" if on else clip_name
	if on:
		for model in _put_away:
			if is_instance_valid(model):
				model.visible = true
		_put_away.clear()
		return
	var gear := player.equipment
	for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip]:
		if grip == null:
			continue
		for model in grip.get_children():
			if model is Node3D and model.visible:
				model.visible = false
				_put_away.append(model)


func _on_hurt(_amount: float) -> void:
	stop()


func _finish(whole: bool) -> void:
	_part = Part.OVER
	_beats.clear()
	_slide_left = 0.0
	player.stats.damaged.disconnect(_on_hurt)
	_show_held(true)
	player.exit_dialogue()
	if whole:
		_let_go()
	else:
		_share_from = _share
		_camera.current = true
		create_tween().tween_property(_pose, ^"influence", 0.0, STOPPED_FADE)
	ended.emit(whole)
	player.get_node(^"InteractionArea")._update_prompt()


func _let_go() -> void:
	if _camera.current:
		player.camera.current = true
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_pose):
		_pose.queue_free()
