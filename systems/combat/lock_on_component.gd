class_name LockOnComponent
extends Node

signal target_changed(target: Node3D)

const GROUP := &"lock_on_target"

@export_group("Targeting")
@export var lock_range: float = 12.0
@export var break_range: float = 16.0
@export var boss_lock_range: float = 20.0
@export var boss_break_range: float = 25.0
@export var acquire_angle_degrees: float = 60.0
@export var lose_sight_time: float = 1.5
@export_flags_3d_physics var sight_mask: int = 1
@export var auto_retarget_on_kill: bool = true

@export_group("Switching")
@export var switch_mouse_distance: float = 160.0
@export var switch_flick_time: float = 0.5
@export var switch_stick_threshold: float = 0.6
@export var switch_cooldown: float = 0.25

@export_group("Camera")
@export var camera_follow_speed: float = 10.0
@export var camera_pitch_offset: float = -0.25
@export var camera_turn_speed: float = 270.0
@export var camera_tilt_speed: float = 120.0
@export var camera_hold_distance: float = 1.0
@export var camera_tilt_distance: float = 2.0

@export_group("Attack Step")
@export var strike_distance: float = 1.0
@export var step_max_distance: float = 1.25

@export_group("Reticle")
@export var reticle_color: Color = Color(1.0, 0.35, 0.3, 0.95)
@export var reticle_size: float = 14.0

var target: Node3D = null

@onready var player: Player = get_parent() as Player

var _unseen_time: float = 0.0
var _switch_push: float = 0.0
var _switch_wait: float = 0.0
var _stick_centred: bool = true
var _reticle_layer: CanvasLayer
var _reticle: Control
var _reticle_visible: bool = false
var _reticle_pos: Vector2
var _pulse_time: float = 0.0

func _ready() -> void:
	# Keeps running while paused only to hide the reticle under menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_reticle()
	if not player.is_node_ready():
		await player.ready
	player.stats.died.connect(release)

func is_locked() -> bool:
	return target != null

func toggle() -> void:
	if is_locked():
		release()
	else:
		_stick_centred = absf(player._look_stick.x) < switch_stick_threshold * 0.5
		_set_target(_find_best_target())

func release() -> void:
	_set_target(null)

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or Dialogue.active or player.is_talking or not player.is_alive():
		return
	if event.is_action_pressed("lock_on"):
		get_viewport().set_input_as_handled()
		toggle()
	elif is_locked():
		_read_switch(event)

func _read_switch(event: InputEvent) -> void:
	var mouse := event as InputEventMouseMotion
	if mouse != null:
		_switch_push += mouse.screen_relative.x
		if absf(_switch_push) >= switch_mouse_distance:
			_switch(signf(_switch_push))
		return
	var stick := event as InputEventJoypadMotion
	if stick == null or stick.axis != JOY_AXIS_RIGHT_X:
		return
	if absf(stick.axis_value) < switch_stick_threshold * 0.5:
		_stick_centred = true
	elif _stick_centred and absf(stick.axis_value) >= switch_stick_threshold:
		_stick_centred = false
		_switch(signf(stick.axis_value))

func _switch(direction: float) -> void:
	_switch_push = 0.0
	if _switch_wait > 0.0:
		return
	var next := _find_side_target(direction)
	if next != null:
		_set_target(next)
		_switch_wait = switch_cooldown

func _physics_process(delta: float) -> void:
	if get_tree().paused or not is_locked():
		return
	if not _is_lockable(target):
		if auto_retarget_on_kill:
			_set_target(_find_nearest_in_front())
		else:
			release()
		return
	var point := get_aim_point()
	if player.global_position.distance_to(point) > (boss_break_range if target is Boss else break_range):
		release()
		return
	if _has_line_of_sight(target, point):
		_unseen_time = 0.0
	else:
		_unseen_time += delta
		if _unseen_time >= lose_sight_time:
			release()
			return
	if not player.smooth_camera:
		steer(delta)

func steer(delta: float) -> void:
	if is_instance_valid(target) and not player.is_talking:
		_steer_camera(get_aim_point(), delta)

func _process(delta: float) -> void:
	if not player.is_node_ready():
		return
	_pulse_time += delta
	_switch_wait = maxf(_switch_wait - delta, 0.0)
	_switch_push = move_toward(_switch_push, 0.0, switch_mouse_distance / switch_flick_time * delta)
	var show: bool = is_locked() and not get_tree().paused and not Dialogue.active \
			and player.camera.current
	if show:
		var point := get_aim_point()
		if player.camera.is_position_behind(point):
			show = false
		else:
			_reticle_pos = player.camera.unproject_position(point)
	_reticle_visible = show
	_reticle.queue_redraw()

func get_aim_point() -> Vector3:
	return aim_point_of(target) if is_locked() else Vector3.ZERO

func aim_point_of(node: Node3D) -> Vector3:
	if node.has_method(&"get_lock_on_point"):
		return node.get_lock_on_point()
	# Collision shapes sit at the body's middle
	for child in node.get_children():
		if child is CollisionShape3D:
			return child.global_position
	return node.global_position + Vector3.UP * 0.5

func step_velocity(windup: float) -> Vector3:
	if not is_locked() or windup <= 0.0:
		return Vector3.ZERO
	var to := target.global_position - player.global_position
	to.y = 0.0
	var gap := to.length() - strike_distance
	if gap <= 0.0 or gap > step_max_distance:
		return Vector3.ZERO
	return to.normalized() * (gap / windup)

func _set_target(new_target: Node3D) -> void:
	if new_target == target:
		return
	target = new_target
	_unseen_time = 0.0
	_switch_push = 0.0
	target_changed.emit(target)

func _find_best_target() -> Node3D:
	var camera := player.camera
	var forward := -camera.global_basis.z
	var max_angle := deg_to_rad(acquire_angle_degrees)
	var best: Node3D = null
	var best_score := INF
	for candidate in _lockable_in_range():
		var point := aim_point_of(candidate)
		var angle := forward.angle_to(point - camera.global_position)
		# Lower is better. Off-screen targets still count, but only if nothing is in view
		var score := angle / max_angle + player.global_position.distance_to(point) / lock_range
		if angle > max_angle:
			score += 10.0
		if score < best_score:
			best_score = score
			best = candidate
	return best

func _find_nearest_in_front() -> Node3D:
	var ahead := -player.spring_arm_pivot.global_basis.z
	var best: Node3D = null
	var best_distance := INF
	for candidate in _lockable_in_range():
		var point := aim_point_of(candidate)
		if ahead.angle_to((point - player.global_position).slide(Vector3.UP)) > deg_to_rad(acquire_angle_degrees):
			continue
		var distance := player.global_position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best

func _find_side_target(direction: float) -> Node3D:
	var from_angle := _view_angle(get_aim_point())
	var best: Node3D = null
	var best_turn := INF
	for candidate in _lockable_in_range():
		if candidate == target:
			continue
		var turn := (_view_angle(aim_point_of(candidate)) - from_angle) * direction
		if turn > 0.0 and turn < best_turn:
			best_turn = turn
			best = candidate
	return best

func _view_angle(point: Vector3) -> float:
	var camera := player.camera
	var right := camera.global_basis.x
	var to := point - camera.global_position
	return atan2(to.dot(right), to.dot(Vector3.UP.cross(right)))

func _lockable_in_range() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(GROUP):
		var candidate := node as Node3D
		if candidate == null or not _is_lockable(candidate):
			continue
		var point := aim_point_of(candidate)
		if player.global_position.distance_to(point) <= (boss_lock_range if candidate is Boss else lock_range) and _has_line_of_sight(candidate, point):
			found.append(candidate)
	return found

func _is_lockable(node: Node3D) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return false
	if not node.is_visible_in_tree():
		return false
	if node.has_method(&"can_be_locked_on") and not node.can_be_locked_on():
		return false
	return true

func _has_line_of_sight(node: Node3D, point: Vector3) -> bool:
	var exclude: Array[RID] = [player.get_rid()]
	if node is CollisionObject3D:
		exclude.append((node as CollisionObject3D).get_rid())
	var space := player.get_world_3d().direct_space_state
	for i in 8:
		var query := PhysicsRayQueryParameters3D.create(player.spring_arm.global_position, point, sight_mask, exclude)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider: Object = hit.collider
		if collider is Node and ((collider as Node).is_in_group(GROUP) or node.is_ancestor_of(collider as Node)):
			exclude.append(hit.rid)
			continue
		return false
	return true

func _steer_camera(point: Vector3, delta: float) -> void:
	var pivot := player.spring_arm_pivot
	var arm := player.spring_arm
	var weight := 1.0 - exp(-camera_follow_speed * delta)
	# Work in the player's local space, same space the pivot rotates in
	var local := player.global_transform.affine_inverse() * point
	if Vector2(local.x, local.z).length() < camera_hold_distance:
		return
	var origin := player.global_transform.affine_inverse() * (arm.global_position + arm.global_basis.x * player.camera.h_offset)
	var to := local - origin
	var flat := Vector2(to.x, to.z).length()
	var turn := deg_to_rad(camera_turn_speed) * delta
	pivot.rotation.y += clampf(angle_difference(pivot.rotation.y, atan2(-to.x, -to.z)) * weight, -turn, turn)
	var pitch := clampf(atan2(to.y, maxf(flat, camera_tilt_distance)) + camera_pitch_offset, -Player.PITCH_LIMIT, Player.PITCH_LIMIT)
	var tilt := deg_to_rad(camera_tilt_speed) * delta
	arm.rotation.x += clampf((pitch - arm.rotation.x) * weight, -tilt, tilt)

func _build_reticle() -> void:
	_reticle_layer = CanvasLayer.new()
	_reticle_layer.layer = 5
	add_child(_reticle_layer)
	_reticle = Control.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.draw.connect(_draw_reticle)
	_reticle_layer.add_child(_reticle)

func _draw_reticle() -> void:
	if not _reticle_visible:
		return
	var shadow := Color(0.0, 0.0, 0.0, reticle_color.a * 0.45)
	var r := reticle_size * (1.0 + 0.08 * sin(_pulse_time * 6.0))
	var p := _reticle_pos
	var diamond := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
	_reticle.draw_polyline(diamond, shadow, 4.0, true)
	_reticle.draw_polyline(diamond, reticle_color, 2.0, true)
	_reticle.draw_circle(p, 3.0, shadow)
	_reticle.draw_circle(p, 2.0, reticle_color)
