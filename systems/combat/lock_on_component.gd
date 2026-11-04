class_name LockOnComponent
extends Node

signal target_changed(target: Node3D)

const GROUP := &"lock_on_target"

@export_group("Targeting")

@export var lock_range: float = 12.0
@export var break_range: float = 16.0
@export var npc_item_lock_range: float = 4.0
@export var npc_item_break_range: float = 6.0
@export var acquire_angle_degrees: float = 60.0

@export var lose_sight_time: float = 1.5
@export_flags_3d_physics var sight_mask: int = 1
@export var auto_retarget_on_kill: bool = true
@export var enemies_take_over_lock: bool = true

@export_group("Camera")
@export var camera_follow_speed: float = 10.0
@export var camera_pitch_offset: float = -0.25

@export_group("Assured Hit")
@export var strike_distance: float = 1.0
@export var lunge_max_distance: float = 3.0
# Push on locked items (like the cube) when hit. 
# 0 = no push
@export var item_hit_impulse: float = 1.5

@export_group("Reticle")
@export var reticle_color: Color = Color(1.0, 0.92, 0.7, 0.95)
@export var reticle_enemy_color: Color = Color(1.0, 0.35, 0.3, 0.95)
@export var reticle_size: float = 14.0

var target: Node3D = null

@onready var player: Player = get_parent() as Player

var _unseen_time: float = 0.0
var _target_is_enemy: bool = false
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
		_set_target(_find_best_target())

func release() -> void:
	_set_target(null)

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or Dialogue.active or player.is_talking:
		return
	if event.is_action_pressed("lock_on"):
		get_viewport().set_input_as_handled()
		toggle()

func _physics_process(delta: float) -> void:
	if get_tree().paused or not is_locked():
		return
	if not _is_lockable(target):
		if _target_is_enemy and auto_retarget_on_kill:
			_set_target(_find_nearest_enemy())
		else:
			release()
		return
	var point := get_aim_point()
	var max_distance := break_range if _target_is_enemy else npc_item_break_range
	if player.global_position.distance_to(point) > max_distance:
		release()
		return
	if _has_line_of_sight(target, point):
		_unseen_time = 0.0
	else:
		_unseen_time += delta
		if _unseen_time >= lose_sight_time:
			release()
			return
	if player.is_talking:
		return
	if not _target_is_enemy and enemies_take_over_lock:
		var enemy := _find_best_in_tier(true)
		if enemy != null:
			_set_target(enemy)
			point = get_aim_point()
	_steer_camera(point, delta)

func _process(delta: float) -> void:
	if not player.is_node_ready():
		return
	_pulse_time += delta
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

# Flat velocity that closes the gap to target
# Zero if not locked or the target can't be hit
func lunge_velocity(windup: float) -> Vector3:
	if not is_locked() or windup <= 0.0 or not _is_hittable(target):
		return Vector3.ZERO
	var to := target.global_position - player.global_position
	to.y = 0.0
	var gap := clampf(to.length() - strike_distance, 0.0, lunge_max_distance)
	if gap <= 0.0:
		return Vector3.ZERO
	return to.normalized() * (gap / windup)

func land_assured_hit(hitbox: HitboxComponent) -> void:
	if not is_locked():
		return
	var hurtbox := _find_hurtbox(target)
	if hurtbox != null:
		hitbox.strike(hurtbox)
		return
	var body := target as RigidBody3D
	if body != null and item_hit_impulse > 0.0:
		var direction := body.global_position - player.global_position
		direction.y = 0.0
		direction = direction.normalized()
		body.apply_central_impulse((direction + Vector3.UP * 0.5) * item_hit_impulse)
		hitbox.hit_landed.emit(direction, false)

func _set_target(new_target: Node3D) -> void:
	if new_target == target:
		return
	target = new_target
	_target_is_enemy = target != null and _find_hurtbox(target) != null
	_unseen_time = 0.0
	target_changed.emit(target)

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(GROUP):
		var candidate := node as Node3D
		if candidate == null or not _is_lockable(candidate) or _find_hurtbox(candidate) == null:
			continue
		var point := aim_point_of(candidate)
		var distance := player.global_position.distance_to(point)
		if distance > lock_range or distance >= best_distance:
			continue
		if not _has_line_of_sight(candidate, point):
			continue
		best_distance = distance
		best = candidate
	return best

## Enemies always win. NPCs and items are only picked when no enemy is lockable
func _find_best_target() -> Node3D:
	var enemy := _find_best_in_tier(true)
	return enemy if enemy != null else _find_best_in_tier(false)

func _find_best_in_tier(enemies: bool) -> Node3D:
	var camera := player.camera
	var camera_forward := -camera.global_basis.z
	var max_angle := deg_to_rad(acquire_angle_degrees)
	var reach := lock_range if enemies else npc_item_lock_range
	var best: Node3D = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(GROUP):
		var candidate := node as Node3D
		if candidate == null or not _is_lockable(candidate):
			continue
		if (_find_hurtbox(candidate) != null) != enemies:
			continue
		var point := aim_point_of(candidate)
		var distance := player.global_position.distance_to(point)
		if distance > reach:
			continue
		if not _has_line_of_sight(candidate, point):
			continue
		var angle := camera_forward.angle_to(point - camera.global_position)
		# Lower is better. Off-screen targets still count, but only if nothing is in view
		var score := angle / max_angle + distance / reach
		if angle > max_angle:
			score += 10.0
		if score < best_score:
			best_score = score
			best = candidate
	return best

func _is_lockable(node: Node3D) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return false
	if not node.is_visible_in_tree():
		return false
	if node.has_method(&"can_be_locked_on") and not node.can_be_locked_on():
		return false
	return true

func _is_hittable(node: Node3D) -> bool:
	return _find_hurtbox(node) != null or (node is RigidBody3D and item_hit_impulse > 0.0)

func _find_hurtbox(node: Node3D) -> HurtboxComponent:
	for child in node.get_children():
		var hurtbox := child as HurtboxComponent
		if hurtbox != null and hurtbox.monitorable and hurtbox.stats.current_health > 0.0:
			return hurtbox
	return null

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
		if collider is Node and (collider as Node).is_in_group(GROUP):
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
	var origin := player.global_transform.affine_inverse() * (arm.global_position + arm.global_basis.x * player.camera.h_offset)
	var to := local - origin
	var flat := Vector2(to.x, to.z).length()
	if flat > 0.3:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-to.x, -to.z), weight)
	var pitch := clampf(atan2(to.y, maxf(flat, 0.01)) + camera_pitch_offset, -Player.PITCH_LIMIT, Player.PITCH_LIMIT)
	arm.rotation.x = lerp_angle(arm.rotation.x, pitch, weight)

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
	var color := reticle_enemy_color if _find_hurtbox(target) != null else reticle_color
	var shadow := Color(0.0, 0.0, 0.0, color.a * 0.45)
	var r := reticle_size * (1.0 + 0.08 * sin(_pulse_time * 6.0))
	var p := _reticle_pos
	var diamond := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
	_reticle.draw_polyline(diamond, shadow, 4.0, true)
	_reticle.draw_polyline(diamond, color, 2.0, true)
	_reticle.draw_circle(p, 3.0, shadow)
	_reticle.draw_circle(p, 2.0, color)
