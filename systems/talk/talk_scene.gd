## One talk: the hero takes his place, the camera glides to where both faces show and back again
extends Node

const TALK_SOUND := preload("res://assets/sfx/life/cloth_2.wav")
const View := preload("res://systems/talk/talk_view.gd")
const Pose := preload("res://systems/talk/talk_pose.gd")
const GLIDE := 0.6
const BIG_GLIDE := 1.2
const BIG_LONGEST := 3.2
const BIG_LIGHT_FROM := 1.5
const HOLD := 0.8
const FADE := 0.35
const CREEP := 0.35
const CREEPS := 24.0
const GLIDE_BACK := 0.45
const HEAD_ROOM := 0.5
const SHOP_FOV := 50.0
const LIGHT := Color(1.0, 0.86, 0.68)
const LIGHT_POWER := 0.55
const LIGHT_REACH := 5.0
const TURN := 7.0
const PACE := 1.7
const THERE := 0.05
const LONGEST := 2.6
const HERO_HEAD := Vector3(0.0, 0.92, 0.0)
const HEAD_ABOVE_NECK := 0.17

enum Part { IN, STAY, BACK }

var view: RefCounted
var player: Player
var speaker: Node3D
var camera: Camera3D
var pose: SkeletonModifier3D

var _part := Part.IN
var _time := 0.0
var _glides := false
var _from: Transform3D
var _from_fov := 0.0
var _walking := false
var _walked := 0.0
var _free := false
var _own_camera := false
var _light := OmniLight3D.new()
var _handed := false
var _follows_box := false
var _big := false
var _crept := 0.0
var _glide := GLIDE
var _longest := LONGEST


static func begin(who: Node3D, hero: Player, shot: Camera3D, turns: bool, may_walk: bool, things: Array[MeshInstance3D], front := Vector3.ZERO, big := false) -> Node:
	var scene: Node = load("res://systems/talk/talk_scene.gd").new()
	scene.speaker = who
	scene.player = hero
	scene.camera = shot
	scene._big = big
	who.add_child(scene)
	scene._begin(turns, may_walk, things, front if front != Vector3.ZERO else who.global_basis.z)
	return scene


## The middle of the face, from the head bone where there is one
static func head_of(who: Node3D) -> Vector3:
	for skeleton: Skeleton3D in who.find_children("*", "Skeleton3D", true, false):
		if not skeleton.is_visible_in_tree():
			continue
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).to_lower().ends_with("head"):
				var bone := skeleton.global_transform * skeleton.get_bone_global_pose(i)
				return bone.origin + Vector3.UP * HEAD_ABOVE_NECK * maxf(skeleton.global_basis.y.length(), 1.0)
	var box := AABB()
	for mesh: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			var part := mesh.global_transform * mesh.get_aabb()
			box = part if box.size == Vector3.ZERO else box.merge(part)
	return box.get_center() if box.size != Vector3.ZERO else who.global_position + HERO_HEAD


func _begin(turns: bool, may_walk: bool, things: Array[MeshInstance3D], front: Vector3) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 950
	player.lock_on.release()
	player.get(&"_camera_rig").show_body()
	if camera == null:
		_own_camera = true
		camera = Camera3D.new()
		camera.near = player.camera.near
		camera.far = player.camera.far
		add_child(camera)
	camera.top_level = true
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	view = View.find_big(player, speaker, HERO_HEAD, head_of(speaker), front, things) if _big else View.find(player, speaker, HERO_HEAD, head_of(speaker), turns, front, may_walk, things)
	var before := player.camera
	_from = before.global_transform.translated_local(Vector3(before.h_offset, before.v_offset, 0.0))
	_from_fov = before.fov
	_glides = before.current and not view.jumps and _is_open(_from.origin, view.eye.origin)
	camera.global_transform = _from if _glides else view.eye
	camera.fov = _from_fov if _glides else view.fov
	camera.current = true
	if not _glides:
		_part = Part.STAY
	if _big:
		_glide = BIG_GLIDE
		_longest = BIG_LONGEST
	shade_play(get_tree(), 0.0)
	if view.jumps:
		_put_hero()
	_walking = view.stand.distance_to(player.global_position) > THERE
	pose = Pose.on(player, _his_face)
	player._play_sfx(&"talk", TALK_SOUND)
	_light.light_color = LIGHT
	_light.light_energy = 0.0
	_light.light_specular = 0.0
	_light.omni_range = LIGHT_REACH
	_light.top_level = true
	add_child(_light)
	_light.global_position = view.eye.origin + Vector3.UP * 0.3
	if _big:
		var hero: Vector3 = view.stand + HERO_HEAD
		_light.global_position = hero + (view.eye.origin - hero).normalized() * BIG_LIGHT_FROM + Vector3.UP * 0.4
	create_tween().tween_property(_light, ^"light_energy", LIGHT_POWER, _glide)


func _put_hero() -> void:
	player.global_position = view.stand
	player.velocity = Vector3.ZERO
	player.armature.rotation.y = player.yaw_toward(open_yaw(view.stand, speaker.global_position))
	player.spring_arm_pivot.rotation.y = player.yaw_toward(speaker.global_position)
	player.reset_physics_interpolation()
	player.settle_camera()


func _his_face() -> Vector3:
	return head_of(speaker) if is_instance_valid(speaker) else player.global_position + HERO_HEAD


func _is_open(from: Vector3, to: Vector3) -> bool:
	for head: Vector3 in [head_of(speaker), player.global_position + HERO_HEAD, view.stand + HERO_HEAD]:
		if Geometry3D.get_closest_point_to_segment(head, from, to).distance_to(head) < HEAD_ROOM:
			return false
	for side: Vector3 in [Vector3.ZERO, Vector3.UP * 0.14, Vector3.DOWN * 0.14, Vector3.RIGHT * 0.14, Vector3.LEFT * 0.14]:
		if view.is_blocked(from + side, to + side):
			return false
	return true


## Turned a little to the camera, as actors stand
func open_yaw(from: Vector3, to: Vector3) -> Vector3:
	var straight := (to - from) * Vector3(1.0, 0.0, 1.0)
	var side: Vector3 = (view.eye.origin - (from + to) * 0.5) * Vector3(1.0, 0.0, 1.0)
	if straight.length() < 0.05 or side.length() < 0.05:
		return from + straight
	return from + straight.normalized().slerp(side.normalized(), View.CHEAT / maxf(straight.angle_to(side), View.CHEAT))


func _physics_process(delta: float) -> void:
	if _free or not is_instance_valid(speaker) or not player.is_talking:
		return
	if _walking:
		_walk(delta)
	elif player.state_machine.current_state.name == &"Talk":
		var yaw := player.yaw_toward(open_yaw(player.global_position, speaker.global_position))
		player.armature.rotation.y = lerp_angle(player.armature.rotation.y, yaw, 1.0 - exp(-TURN * delta))


func _walk(delta: float) -> void:
	_walked += delta
	var gap: Vector3 = (view.stand - player.global_position) * Vector3(1.0, 0.0, 1.0)
	if gap.length() < THERE or _walked > _longest or player.state_machine.current_state.name != &"Talk":
		_walking = false
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		return
	var speed := minf(PACE, gap.length() / delta * 0.5) * smoothstep(-0.1, 0.25, _walked) * clampf(gap.length() / 0.3, 0.35, 1.0)
	player.velocity.x = gap.normalized().x * speed
	player.velocity.z = gap.normalized().z * speed
	var face := gap if gap.length() > 0.4 and gap.dot(speaker.global_position - player.global_position) > 0.0 else open_yaw(player.global_position, speaker.global_position) - player.global_position
	player.armature.rotation.y = lerp_angle(player.armature.rotation.y, player.yaw_toward(player.global_position + face), 1.0 - exp(-TURN * delta))


func is_walking() -> bool:
	return _walking


func is_gliding() -> bool:
	return _part == Part.IN


## For speakers without a talk of their own: ends by itself once the hero is let go
func follow_box() -> void:
	_follows_box = true


## A new view for where both stand now, with no glide
func look_again() -> void:
	view = View.find(player, speaker, HERO_HEAD, head_of(speaker), true, speaker.global_basis.z, false, view._things)
	camera.global_transform = view.eye
	camera.fov = view.fov


func _watch_box() -> void:
	var now := get_viewport().get_camera_3d()
	_handed = _handed or (now != camera and is_instance_valid(player) and now != player.camera)
	if not is_instance_valid(player) or not player.is_talking:
		_follows_box = false
		finish()
	elif Dialogue.active and not camera.current and player.camera.current:
		camera.global_transform = view.eye
		camera.fov = view.fov
		camera.current = true


func _process(delta: float) -> void:
	if _follows_box:
		_watch_box()
	if _part == Part.STAY and _big and not _free and is_instance_valid(camera) and camera.current:
		_crept += delta
		camera.global_transform = view.eye.translated_local(Vector3.FORWARD * CREEP * smoothstep(0.0, 1.0, _crept / CREEPS))
	if _part == Part.STAY:
		return
	if not is_instance_valid(camera) or not camera.current:
		_part = Part.STAY
		if _free:
			queue_free()
		return
	_time += delta
	var back := _part == Part.BACK
	var part := _time / (GLIDE_BACK if back else _glide)
	var share := smoothstep(0.0, 1.0, part)
	var hero := player.camera.global_transform.translated_local(Vector3(player.camera.h_offset, player.camera.v_offset, 0.0))
	camera.global_transform = _from.interpolate_with(hero if back else view.eye, share)
	camera.fov = lerpf(_from_fov, player.camera.fov if back else view.fov, share)
	if part < 1.0:
		return
	_part = Part.STAY
	if back:
		player.camera.current = true
		queue_free()


## Bars, coins and hotbar make room for the picture
static func shade_play(tree: SceneTree, shown: float) -> void:
	for hud in tree.get_nodes_in_group(&"hud"):
		for part: NodePath in [^"Margin", ^"Coins"]:
			_fade(hud.get_node_or_null(part), shown)
	for hotbar in tree.get_nodes_in_group(Hotbar.GROUP):
		_fade(hotbar.get_node_or_null(^"Tray"), shown, ^"self_modulate:a")
		_fade(hotbar.get_node_or_null(^"Tray/Row"), shown)


static func _fade(part: Node, shown: float, what := ^"modulate:a") -> void:
	if part is CanvasItem and part.is_inside_tree():
		part.create_tween().tween_property(part, what, shown, FADE)


## Nobody holds the hero any more, but the picture stays
func let_go() -> void:
	_free = true
	_part = Part.STAY
	_handed = true
	_walking = false
	if is_instance_valid(pose):
		pose.listening = false


## The camera goes back to the hero, who takes his weapon again
func finish() -> void:
	_free = true
	_walking = false
	if _big and is_instance_valid(speaker) and speaker.is_inside_tree() and (speaker as Boss).is_awake():
		if is_instance_valid(pose):
			pose.finish()
		_wait_for_fight()
		return
	shade_play(get_tree(), 1.0)
	create_tween().tween_property(_light, ^"light_energy", 0.0, GLIDE_BACK)
	if is_instance_valid(pose):
		pose.finish()
	if _handed or not is_instance_valid(player) or not player.camera.current:
		queue_free()
		return
	_from = camera.global_transform
	_from_fov = camera.fov
	if player.is_alive() and _is_open(_from.origin, player.camera.global_position):
		_time = 0.0
		_part = Part.BACK
		camera.current = true
	else:
		queue_free()


## The picture stays on him until his fight begins with a scene of its own
func _wait_for_fight() -> void:
	if _handed:
		queue_free()
		return
	_handed = true
	camera.current = true
	var waiting := create_tween()
	waiting.tween_property(_light, ^"light_energy", 0.0, HOLD)
	waiting.tween_callback(queue_free)


## Only the speaker, for the shop that opens over the talk
func show_speaker() -> void:
	drop()
	camera.global_transform = view.eye.looking_at(head_of(speaker) + Vector3.DOWN * 0.22)
	camera.fov = SHOP_FOV


func drop() -> void:
	if _free and _part == Part.BACK and is_instance_valid(camera) and camera.current:
		player.camera.current = true
	_part = Part.STAY
	queue_free()


func _exit_tree() -> void:
	if not (is_instance_valid(player) and player.is_talking):
		shade_play(get_tree(), 1.0)
	if _own_camera and is_instance_valid(camera) and camera.current and is_instance_valid(player) and player.is_inside_tree():
		player.camera.current = true
