extends RefCounted

const TELEPORT := 1.0
const RISE_RATE := 14.0
const RISE_LAG := 0.2
const EASE_OUT := 6.0
const SLIDE := 28.0
const SHOULDER_SLIDE := 8.0
const AHEAD: Array[float] = [0.1, 0.2, 0.3]
const TURN_AHEAD := 0.7
const ARM_FREE := 0.07
const ARM_BEND := 0.03
const UP_FROM := deg_to_rad(15.0)
const UP_REACH := 0.42
const UP_RATE := 10.0
const EYE_CLEAR := 0.4
const RAISE_FULL := 0.35
const RAISE_TOP := 0.03
const RAISE_RATE := 8.0
const BOSS_BACK := 1.2
const BOSS_SECONDS := 1.6
const HEAD_NEAR := 0.42
const HEAD_CLEAR := 0.5
const VEIL_LAYER := 512
const VEIL_NEAR := 1.2
const VEIL_BACK := 1.7
const VEIL_SLIDE := 14.0
const VEIL_RADIUS := 0.3
const ROOM := 0.5
const ROOM_RATE := 14.0
const ROOM_NEAR := 0.7

var _player: Player
var _was := Vector3.ZERO
var _height := 0.0
var _origin := Vector3.ZERO
var _reach := 0.0
var _side := 0.0
var _yaw := 0.0
var _turning := 0.0
var _hurry := 0.0
var _limit := INF
var _up := 0.0
var _raise := 0.0
var _boss_near := false
var _boss := 0.0
var _starting := 0
var _beyond := false
var _veiled := false
var _push := Vector3.ZERO
var _aside := Vector3.ZERO
var _veil_query := PhysicsShapeQueryParameters3D.new()
var _room_query := PhysicsShapeQueryParameters3D.new()
var _hidden := {}


func _init(player: Player) -> void:
	_player = player
	var ball := SphereShape3D.new()
	ball.radius = VEIL_RADIUS
	_veil_query.shape = ball
	_veil_query.collision_mask = VEIL_LAYER
	ball = SphereShape3D.new()
	ball.radius = ROOM
	_room_query.shape = ball


func start() -> void:
	var tree := _player.get_tree()
	tree.root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var pivot := _player.spring_arm_pivot
	pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pivot.top_level = true
	_player.spring_arm.set_physics_process_internal(false)
	settle()
	if not _player.tree_exiting.is_connected(_interpolate):
		_player.tree_exiting.connect(_interpolate.bind(tree, false))
	_starting = 2


func smooth_now() -> void:
	_starting = 0
	_interpolate(_player.get_tree(), true)
	settle()


func _interpolate(tree: SceneTree, on: bool) -> void:
	tree.physics_interpolation = on
	Engine.physics_jitter_fix = 0.0 if on else 0.5


func stop() -> void:
	_starting = 0
	_interpolate(_player.get_tree(), false)
	show_body()
	_player.spring_arm_pivot.top_level = false
	_player.spring_arm_pivot.position = Vector3.ZERO
	_player.spring_arm.spring_length = _reach
	_player.spring_arm.set_physics_process_internal(true)
	_player.camera.position = Vector3(0.0, 0.0, _reach)


func settle() -> void:
	_player.reset_physics_interpolation()
	_was = _player.global_position
	_height = _was.y
	_yaw = _player.spring_arm_pivot.rotation.y
	_turning = 0.0
	_hurry = 0.0
	_limit = INF
	_place_pivot(_was)
	_up = _look_up()
	_beyond = false
	_reach = _settled_reach()
	_clear_ground(INF)
	_reach = _settled_reach()
	_side = _free_side(_eye(_reach))
	_aside = _off_veil()
	_push = _wanted_push()
	_place_camera()


func tick(delta: float) -> void:
	_was = _player.global_position
	_player._ignore_enemies()
	var yaw := _player.spring_arm_pivot.rotation.y
	_turning = lerpf(_turning, angle_difference(_yaw, yaw) / delta, 0.3)
	_yaw = yaw
	_look_ahead()
	if Engine.get_physics_frames() % 10 == 0:
		_boss_near = _in_boss_fight()


func follow(delta: float) -> void:
	if _starting > 0:
		_starting -= 1
		if _starting == 0:
			smooth_now()
	var now := _player.global_position
	if now.distance_to(_was) > TELEPORT:
		settle()
	_player.lock_on.steer(delta)
	var body := _was.lerp(now, Engine.get_physics_interpolation_fraction())
	_height = lerpf(_height, body.y, 1.0 - exp(-RISE_RATE * delta))
	_height = clampf(_height, body.y - RISE_LAG, body.y + RISE_LAG)
	_place_pivot(body)
	_boss = move_toward(_boss, 1.0 if _boss_near else 0.0, delta / BOSS_SECONDS)
	_up = lerpf(_up, _look_up(), 1.0 - exp(-UP_RATE * delta))
	_clear_ground(delta)
	_pull(delta)
	_shift(delta)
	var aside := _off_veil()
	_aside = _aside.move_toward(aside, VEIL_SLIDE * delta) if aside.length() >= _aside.length() else _aside.lerp(aside, 1.0 - exp(-EASE_OUT * delta))
	var push := _wanted_push()
	var rate := ROOM_RATE if push.length() > _push.length() else EASE_OUT
	_push = _push.lerp(push, 1.0 - exp(-rate * delta))
	_place_camera()


func show_body() -> void:
	for part: Variant in _hidden:
		if is_instance_valid(part):
			part.cast_shadow = _hidden[part] as GeometryInstance3D.ShadowCastingSetting
	_hidden.clear()


func _place_pivot(body: Vector3) -> void:
	_player.spring_arm_pivot.global_position = Vector3(body.x, _height, body.z)
	_origin = _player.spring_arm.global_position


func _pull(delta: float) -> void:
	var full := _full_reach()
	var free := _settled_reach()
	var goal := minf(free, _limit)
	if goal >= _reach:
		_reach = lerpf(_reach, goal, 1.0 - exp(-EASE_OUT * delta))
		return
	_reach = maxf(_reach - _hurry * delta, goal)
	if _reach <= free:
		return
	var slid := maxf(_reach - (VEIL_SLIDE if _veiled else SLIDE) * delta, free)
	_reach = slid if _is_open(_origin, _eye(slid)) else free


func _shift(delta: float) -> void:
	var eye := _eye(_reach)
	var right := _right()
	var free := _free_side(eye)
	if free >= _side:
		_side = lerpf(_side, free, 1.0 - exp(-EASE_OUT * delta))
		return
	var slid := maxf(_side - SHOULDER_SLIDE * delta, free)
	_side = slid if _is_open(eye, eye + right * slid) else free


func _place_camera() -> void:
	var pitch := _player.spring_arm.rotation.x
	var arm := Basis(Vector3.RIGHT, _arm_pitch() - pitch)
	_player.spring_arm.spring_length = _reach
	var shift := _shifted()
	_player.camera.position = arm * Vector3(0.0, 0.0, _reach) + _player.spring_arm.global_basis.inverse() * shift
	_player.camera.h_offset = _side
	var gap := (_eye(_reach) + _right() * _side + shift - _origin).length()
	if gap < HEAD_NEAR and _player.camera.current:
		_hide_body()
	elif (gap > HEAD_CLEAR or not _player.camera.current) and not _hidden.is_empty():
		show_body()


func _hide_body() -> void:
	for part: GeometryInstance3D in _player.armature.find_children("*", "GeometryInstance3D", true, false):
		if not _hidden.has(part):
			_hidden[part] = part.cast_shadow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _look_ahead() -> void:
	_hurry = 0.0
	_limit = INF
	var full := _full_reach()
	var moving := _player.velocity * Vector3(1.0, 0.0, 1.0)
	for seconds in AHEAD:
		var turn := clampf(_turning * seconds, -TURN_AHEAD, TURN_AHEAD)
		var from := _origin + moving * seconds
		if _player._free_part(_origin, moving * seconds) < 1.0:
			continue
		var free := _free_reach(from, _boom().rotated(Vector3.UP, turn), full)
		_limit = minf(_limit, free)
		_hurry = maxf(_hurry, (_reach - free) / seconds)


func _free_reach(from: Vector3, boom: Vector3, full: float) -> float:
	var free := full * _player._free_part(from, boom * full)
	var front := free * _veil_part(from, boom * free)
	return front if front > (VEIL_BACK if _beyond else VEIL_NEAR) else free


func _settled_reach() -> float:
	var full := _full_reach()
	var boom := _boom()
	var free := _free_reach(_origin, boom, full)
	_veiled = free < full * _player._free_part(_origin, boom * full) - 0.001
	_beyond = not _veiled and _veil_part(_origin, boom * free) < 1.0
	return free


func _veil_part(from: Vector3, motion: Vector3) -> float:
	_veil_query.transform.origin = from
	_veil_query.motion = motion
	return _player.get_world_3d().direct_space_state.cast_motion(_veil_query)[0]


func _free_side(eye: Vector3) -> float:
	var across := _right() * _player._shoulder
	var part := _veil_part(eye, across)
	return _player._shoulder * minf(_player._free_part(eye, across), part if part > 0.0 else 1.0)


func _shifted() -> Vector3:
	var shift := _aside + _push
	var back := _origin - _eye(_reach) - _right() * _side
	var toward := back.normalized()
	return shift - toward * maxf(shift.dot(toward) - maxf(back.length() - ROOM_NEAR, 0.0), 0.0)


func _off_veil() -> Vector3:
	var space := _player.get_world_3d().direct_space_state
	var lens := _eye(_reach) + _right() * _side
	_veil_query.transform.origin = lens
	var wall := space.get_rest_info(_veil_query)
	if wall.is_empty():
		return Vector3.ZERO
	var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(_origin, lens, VEIL_LAYER))
	var normal: Vector3 = wall.normal if face.is_empty() else face.normal
	var point: Vector3 = wall.point if face.is_empty() else face.position
	return normal * maxf(VEIL_RADIUS - (lens - point).dot(normal), 0.0)


func _wanted_push() -> Vector3:
	var from := _eye(_reach) + _right() * _side + _aside
	var lens := from
	_room_query.collision_mask = _player._camera_query.collision_mask
	_room_query.exclude = _player._camera_query.exclude
	for i in 2:
		_room_query.transform.origin = lens
		var touch := _player.get_world_3d().direct_space_state.get_rest_info(_room_query)
		if touch.is_empty() or touch.normal.y > 0.7:
			break
		lens += touch.normal * maxf(ROOM - (lens - touch.point).dot(touch.normal), 0.0)
	var push := (lens - from).limit_length(ROOM)
	return push * _player._free_part(from, push)


func _is_open(from: Vector3, eye: Vector3) -> bool:
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, eye, _player._camera_query.collision_mask, _player._camera_query.exclude)
	if space.intersect_ray(query).is_empty():
		return true
	query.from = eye
	query.to = from
	query.hit_back_faces = false
	var hit := space.intersect_ray(query)
	return not hit.is_empty() and hit.normal != Vector3.ZERO and (hit.position as Vector3).distance_to(eye) > Player.CAMERA_RADIUS


func _in_boss_fight() -> bool:
	for node in _player.get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var boss := node as Boss
		if boss != null and boss.is_alive() and boss.is_fighting() and boss.state_machine.current_state != null \
				and boss.state_machine.current_state.name != &"Idle" and boss.holds_player():
			return true
	return false


func _full_reach() -> float:
	return (_player._arm_length + BOSS_BACK * smoothstep(0.0, 1.0, _boss)) * lerpf(1.0, UP_REACH, _up)


func _look_up() -> float:
	return smoothstep(UP_FROM, Player.LOOK_UP_LIMIT, _player.spring_arm.rotation.x)


func _clear_ground(delta: float) -> void:
	var pitch := _player.spring_arm.rotation.x
	var part := smoothstep(ARM_FREE, RAISE_FULL, pitch)
	var goal := 0.0
	if part > 0.0:
		var over := _origin + _player.spring_arm_pivot.global_basis.z * _reach
		var query := PhysicsRayQueryParameters3D.create(over + Vector3.UP * 0.6, over + Vector3.DOWN * 2.0, _player._camera_query.collision_mask, _player._camera_query.exclude)
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var wanted := asin(clampf((_origin.y - hit.position.y - EYE_CLEAR) / maxf(_reach, 0.1), -1.0, 1.0))
			goal = part * maxf(_bent(pitch) - maxf(wanted, RAISE_TOP), 0.0)
	_raise = lerpf(_raise, goal, 1.0 - exp(-RAISE_RATE * delta))


func _arm_pitch() -> float:
	return _bent(_player.spring_arm.rotation.x) - _raise


func _bent(pitch: float) -> float:
	return pitch if pitch <= ARM_FREE else ARM_FREE + ARM_BEND * (1.0 - exp((ARM_FREE - pitch) / ARM_BEND))


func _boom() -> Vector3:
	return _player.spring_arm_pivot.global_basis * Basis(Vector3.RIGHT, _arm_pitch()).z


func _right() -> Vector3:
	return _player.spring_arm_pivot.global_basis.x


func _eye(reach: float) -> Vector3:
	return _origin + _boom() * reach
