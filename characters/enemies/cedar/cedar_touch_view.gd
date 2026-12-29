## The hero and the sleeping tree in one picture: from the side while he lays his hand on it, then up along the light
extends Node

const TalkScene := preload("res://systems/talk/talk_scene.gd")
const FOV := 50.0
const GLIDE := 1.1
const BACK := 0.9
const CUT_SHORT := 0.3
const RISE := 2.6
const CLOSE := Vector3(2.2, 0.75, 2.5)
const CLOSE_AIM := Vector3(0.35, 1.25, -0.1)
const WIDE := Vector3(6.3, 0.5, 4.4)
const WIDE_AIM := Vector3(0.0, 3.0, 0.0)
const BUD := Vector3(2.6, 1.0, 2.6)
const BUD_AIM := Vector3(0.3, 1.7, -0.1)
const LIGHT := Color(1.0, 0.86, 0.68)
const LIGHT_POWER := 0.5
const LIGHT_AT := Vector3(2.2, 1.7, 0.6)
const LIGHT_REACH := 4.0

var player: Player

var _camera := Camera3D.new()
var _light := OmniLight3D.new()
var _home: Transform3D
var _side := 1.0
var _from: Transform3D
var _from_fov := 0.0
var _time := 0.0
var _rise := 0.0
var _rises := false
var _leaving := false
var _leave_time := 0.0
var _leaves_in := BACK
var _shots: Array[Transform3D] = []


## front is the tree's face, side the side of it the picture is taken from. bud keeps the picture on the blossom
static func begin(tree: Node3D, who: Player, front: Vector3, side: float, bud := false) -> Node:
	var view: Node = load("res://characters/enemies/cedar/cedar_touch_view.gd").new()
	view.player = who
	view._home = Transform3D(Basis.looking_at(-front), tree.global_position)
	view._side = side
	tree.add_child(view)
	view._begin(bud)
	return view


func _begin(bud: bool) -> void:
	process_priority = 950
	_camera.top_level = true
	add_child(_camera)
	_camera.near = player.camera.near
	_camera.far = player.camera.far
	_from = _seen_by_player()
	_from_fov = player.camera.fov
	_camera.global_transform = _from
	_camera.fov = _from_fov
	_camera.make_current()
	_light.top_level = true
	_light.light_color = LIGHT
	_light.light_energy = 0.0
	_light.light_specular = 0.0
	_light.omni_range = LIGHT_REACH
	add_child(_light)
	_light.global_position = _place(LIGHT_AT)
	create_tween().tween_property(_light, ^"light_energy", LIGHT_POWER, GLIDE)
	_shots.assign([_shot(BUD, BUD_AIM)] if bud else [_shot(CLOSE, CLOSE_AIM), _shot(WIDE, WIDE_AIM)])
	TalkScene.shade_play(get_tree(), 0.0)
	Dialogue.shade_hud(true)


## x is before his face, z to the side
func _place(at: Vector3) -> Vector3:
	return _home * Vector3(at.z * _side, at.y, at.x)


func _shot(eye: Vector3, aim: Vector3) -> Transform3D:
	var from := _place(eye)
	return Transform3D(Basis.IDENTITY, from).looking_at(_place(aim))


func _seen_by_player() -> Transform3D:
	return player.camera.global_transform.translated_local(Vector3(player.camera.h_offset, player.camera.v_offset, 0.0))


## Round the trunk, so that the camera never flies through the hero
func _round(from: Transform3D, to: Transform3D, share: float) -> Transform3D:
	var a := from.origin - _home.origin
	var b := to.origin - _home.origin
	var turn := lerp_angle(atan2(a.x, a.z), atan2(b.x, b.z), share)
	var far := lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), share)
	var there := Vector3(sin(turn) * far, lerpf(a.y, b.y, share), cos(turn) * far)
	return Transform3D(from.interpolate_with(to, share).basis, _home.origin + there)


## Back to this picture after the hero's own camera took over
func hold() -> void:
	_camera.make_current()


## Up along the trunk, once the light runs through it
func rise() -> void:
	_rises = _shots.size() > 1


func leave(quickly := false) -> void:
	if _leaving:
		return
	_leaving = true
	_leaves_in = CUT_SHORT if quickly else BACK
	_from = _camera.global_transform
	_from_fov = _camera.fov
	_camera.make_current()
	create_tween().tween_property(_light, ^"light_energy", 0.0, _leaves_in)
	_give_back_hud()


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	if _leaving:
		_leave_time += delta
		var back := smoothstep(0.0, 1.0, _leave_time / _leaves_in)
		_camera.global_transform = _round(_from, _seen_by_player(), back)
		_camera.fov = lerpf(_from_fov, player.camera.fov, back)
		if _leave_time >= _leaves_in:
			queue_free()
		return
	_time += delta
	if _rises:
		_rise += delta
	var there := _shots[0].interpolate_with(_shots[-1], smoothstep(0.0, 1.0, _rise / RISE))
	var share := smoothstep(0.0, 1.0, _time / GLIDE)
	_camera.global_transform = _round(_from, there, share)
	_camera.fov = lerpf(_from_fov, FOV, share)


func _exit_tree() -> void:
	if _camera.current and is_instance_valid(player) and player.is_inside_tree():
		player.camera.make_current()
	if not _leaving:
		_give_back_hud()


func _give_back_hud() -> void:
	TalkScene.shade_play(get_tree(), 1.0)
	Dialogue.shade_hud(Dialogue.active)
