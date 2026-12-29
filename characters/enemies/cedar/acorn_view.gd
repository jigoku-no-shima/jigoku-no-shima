extends Camera3D

const GLIDE := 0.7
const BACK := 0.8
const LENS := 46.0
const FAR := 1.9
const AHEAD := 0.55
const HIGH := 0.72
const AIM_BACK := 0.12
const AIM_HIGH := 0.52
const CLOSEST := 0.9
const ROOM_ABOVE := 0.42
const SINKS := 0.9
const SKIN := 0.15

var _player: Player
var _home: Camera3D
var _from: Transform3D
var _from_lens := 0.0
var _there: Transform3D
var _time := 0.0
var _left := -1.0
var _sinks := -1.0
var _above: Transform3D
var yaw := 0.0
var ahead := Vector3.FORWARD
var side := Vector3.RIGHT


static func begin(who: Player, trunk: Vector3, way: float) -> Camera3D:
	var view := new()
	view._player = who
	view.yaw = way
	view._set_place(trunk)
	who.get_parent().add_child(view)
	return view


func _set_place(trunk: Vector3) -> void:
	ahead = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	side = ahead.cross(Vector3.UP)
	if side.dot(trunk - _player.global_position) > 0.0:
		side = -side
	var aim := _player.global_position - ahead * AIM_BACK + Vector3.UP * AIM_HIGH
	var eye := _player.global_position + side * FAR + ahead * AHEAD + Vector3.UP * HIGH
	var ray := PhysicsRayQueryParameters3D.create(aim, eye, 1, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		eye = aim + (eye - aim).limit_length(maxf(aim.distance_to(hit.position) - SKIN, CLOSEST))
	_there = Transform3D(Basis.IDENTITY, eye).looking_at(aim)
	_above = Transform3D(Basis.IDENTITY, eye).looking_at(aim + Vector3.UP * ROOM_ABOVE)
	process_priority = 960


func _take_over() -> void:
	_home = _player.get_viewport().get_camera_3d()
	_from = _seen_from(_home)
	_from_lens = _home.fov
	far = _home.far
	near = _home.near


func _seen_from(camera: Camera3D) -> Transform3D:
	return camera.global_transform.translated_local(Vector3(camera.h_offset, camera.v_offset, 0.0))


func follow() -> void:
	_sinks = 0.0


func leave() -> void:
	_left = 0.0


func end(_whole: bool) -> void:
	if _left < 0.0:
		leave()


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		queue_free()
		return
	if _time == 0.0:
		_take_over()
	make_current()
	_time += delta
	var share := smoothstep(0.0, GLIDE, _time)
	var from := _from
	var lens := _from_lens
	if _left >= 0.0:
		_left += delta
		share *= 1.0 - smoothstep(0.0, BACK, _left)
		if not is_instance_valid(_home):
			_home = _player.camera
		from = _seen_from(_home)
		lens = _home.fov
	if _sinks >= 0.0:
		_sinks += delta
	global_transform = from.interpolate_with(_above.interpolate_with(_there, smoothstep(0.0, SINKS, _sinks)), share)
	fov = lerpf(lens, LENS, share)
	if _left >= BACK:
		_home.make_current()
		queue_free()
