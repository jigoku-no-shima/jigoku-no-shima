class_name Enemy
extends CharacterBody3D

@onready var stats: StatsComponent = $StatsComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var state_machine: StateMachine = $StateMachine
@onready var hitbox: HitboxComponent = $HitboxComponent

@export var aggro_range: float = 8.0
@export var attack_range: float = 1.5
@export var attack_duration: float = 0.4
@export var death_linger: float = 1.0
@export var idle_duration: float = 2.0
@export var waypoints: Array[Node3D] = []
@export var waypoint_reach_distance: float = 0.5
@export var attack_cooldown: float = 0.8
@export var hurt_duration: float = 0.25
@export var anim_player: AnimationPlayer
@export var patrol_speed: float = 1.5
@export var alert_duration: float = 0.0
@export var attack_hit_start: float = 0.0
@export var attack_hit_end: float = 0.4
@export var run_anim_speed: float = 1.0
@export var stun_duration: float = 1.0
@export var walk_anim: StringName = &"walk"
@export var attack_anim: StringName = &"attack"
@export var death_anim: StringName = &"death"

@export_group("Knockback")
@export var knockback_force: float = 9.0
@export var knockback_friction: float = 10.0
@export var knockback_lift: float = 1.2

@export_group("Death")
@export var death_sounds: Array[AudioStream] = []
@export var death_pop_delay: float = 0.1

@export_group("Sound")
@export var notice_sound: AudioStream
@export var hurt_sound: AudioStream
@export var stun_sound: AudioStream

@export_group("Reward")
## Id missions use for this enemy in DEFEAT steps
@export var enemy_id: StringName = &""
@export var coin_reward: int = 0
@export var drop_item_id: StringName = &""
@export_range(0.0, 1.0) var drop_chance: float = 1.0

@export_group("Awareness")
@export var leash_distance: float = 15.0
@export var return_timeout: float = 10.0
@export var eye_height: float = 1.0
@export var ledge_drop: float = 6.0
@export var ledge_look_ahead: float = 0.8
## Heal to full after walking back home
@export var heal_on_return: bool = true

const SpotSound := preload("res://systems/audio/spot_sound.gd")
const LERP_VAL := 0.15
const PERCH_REACH := 1.0
const SafeZone := preload("res://characters/enemies/safe_zone.gd")
const TARGET_GROUP := &"enemy_target"
const RETARGET_MARGIN := 1.5
const REPATH_FRAMES := 15
const PATH_REACH := 0.3
const PATH_SEARCH := 60.0
const STEP_HEIGHT := 0.35
const BLOCK_REACH := 0.05
const MOVING_SPEED := 0.3
const SPREAD_REACH := 1.6
const SPREAD_ANGLE := 70.0
const STRIKE_ANGLE := 30.0
const HOME_MARGIN := 2.0

var home_position: Vector3
var _player: Node3D
var _target: Node3D
var _stun_for: float = 0.0
var _path: PackedVector3Array = []
var _path_index: int = 0
var _repath_frame: int = 0

func _ready() -> void:
	add_to_group(LockOnComponent.GROUP)
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	stats.died.connect(_on_died)
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.hit_received.connect(_play_hurt_sound.unbind(1))
	hitbox.hit_parried.connect(_on_hit_parried)
	home_position = global_position
	if drop_item_id != &"" and not Items.exists(drop_item_id):
		push_error("Enemy: unknown drop_item_id %s on %s" % [drop_item_id, name])
	
func get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
	
func distance_to_player() -> float:
	var player := get_player()
	if player == null:
		return INF
	return global_position.distance_to(player.global_position)
	
func horizontal_distance_to(point: Vector3) -> float:
	var flat := point - global_position
	flat.y = 0.0
	return flat.length()

## Who it is after, or null when nobody is (the player wears the Halo and no escort is near)
func get_target() -> Node3D:
	if not _is_target(_target):
		var player := get_player()
		_target = player if _is_target(player) else null
	return _target

## True while the player wears gear (the Halo) that makes enemies leave them alone
func player_calms_enemies() -> bool:
	var player := get_player() as Player
	if player == null:
		return false
	for item in player.equipment.equipped_items():
		if item.calms_enemies:
			return true
	return false

func player_is_down() -> bool:
	var player := get_player() as Player
	return player != null and not player.is_alive()

func distance_to_target() -> float:
	var target := get_target()
	if target == null:
		return INF
	return global_position.distance_to(target.global_position)

func is_target_safe() -> bool:
	var target := get_target()
	return target != null and SafeZone.covers(get_tree(), target.global_position)

func can_notice_target() -> bool:
	var best := _closest_noticeable()
	if best != null:
		_target = best
	return best != null

func update_target() -> void:
	var best := _closest_noticeable()
	if best == null or best == get_target():
		return
	if global_position.distance_to(best.global_position) + RETARGET_MARGIN < distance_to_target():
		_target = best

func can_target_escorts() -> bool:
	return true

func _candidates() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var player := get_player()
	if player != null and not player_calms_enemies() and not player_is_down():
		found.append(player)
	if can_target_escorts():
		for node in get_tree().get_nodes_in_group(TARGET_GROUP):
			if _is_target(node):
				found.append(node)
	return found

func _is_target(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node == get_player():
		return not player_calms_enemies() and not player_is_down()
	return can_target_escorts() and node.is_in_group(TARGET_GROUP) and node.call(&"can_be_attacked")

func _closest_noticeable() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for candidate in _candidates():
		var distance := global_position.distance_to(candidate.global_position)
		if distance > aggro_range or distance >= best_distance:
			continue
		if SafeZone.covers(get_tree(), candidate.global_position) or not _can_see(candidate):
			continue
		best = candidate
		best_distance = distance
	return best

func _can_see(target: Node3D) -> bool:
	var eye := Vector3.UP * eye_height
	var query := PhysicsRayQueryParameters3D.create(global_position + eye, target.global_position + eye, collision_mask, _self_and_player())
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	
func can_notice_player() -> bool:
	if distance_to_player() > aggro_range or is_player_safe():
		return false
	return can_see_player()

func can_see_player() -> bool:
	var player := get_player()
	if player == null:
		return false
	var eye := Vector3.UP * eye_height
	var query := PhysicsRayQueryParameters3D.create(global_position + eye, player.global_position + eye, collision_mask, _self_and_player())
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func is_player_safe() -> bool:
	var player := get_player()
	return player != null and SafeZone.covers(get_tree(), player.global_position)

func can_leash() -> bool:
	return true

func is_far_from_home() -> bool:
	return can_leash() and horizontal_distance_to(home_position) > leash_distance

func give_up_chase() -> void:
	state_machine.change_state(&"Return" if can_leash() else &"Idle")

func leads_into_safe_zone(direction: Vector3) -> bool:
	return SafeZone.covers(get_tree(), global_position + direction * ledge_look_ahead)

func can_step_toward(direction: Vector3) -> bool:
	if leads_into_safe_zone(direction):
		return false
	var ahead := global_position + direction * ledge_look_ahead
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 2.0, ahead + Vector3.DOWN * ledge_drop, collision_mask, _self_and_player())
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	
func is_alive() -> bool:
	return stats.current_health > 0.0

func can_be_locked_on() -> bool:
	return is_alive()
	
func _self_and_player() -> Array[RID]:
	var exclude: Array[RID] = [get_rid()]
	var player := get_player() as CollisionObject3D
	if player != null:
		exclude.append(player.get_rid())
	for node in get_tree().get_nodes_in_group(TARGET_GROUP) + get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if node is CollisionObject3D:
			exclude.append((node as CollisionObject3D).get_rid())
	return exclude

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif _is_on_player():
		_slide_off_player()

func _is_on_player() -> bool:
	var player := get_player()
	if player == null or horizontal_distance_to(player.global_position) > PERCH_REACH:
		return false
	var hit := KinematicCollision3D.new()
	return test_move(global_transform, -up_direction * 0.1, hit) and hit.get_collider() == player

func _slide_off_player() -> void:
	var away := global_position - get_player().global_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = global_basis.z
	away = away.normalized() * stats.get_stat(StatNames.MOVE_SPEED)
	velocity.x = away.x
	velocity.z = away.z
		
func move_toward_point(point: Vector3, speed: float) -> void:
	if not is_on_floor():
		face_toward(point)
		return
	var direction := point - global_position
	direction.y = 0.0
	direction = direction.normalized()
	if direction != Vector3.ZERO and not can_step_toward(direction):
		velocity.x = 0.0
		velocity.z = 0.0
		face_toward(point)
		return
	velocity.x = lerp(velocity.x, direction.x * speed, LERP_VAL)
	velocity.z = lerp(velocity.z, direction.z * speed, LERP_VAL)
	face_toward(point)
	
func walk_toward(point: Vector3, speed: float) -> void:
	if not is_on_floor():
		face_toward(point)
		return
	var step := _next_step(point)
	var direction := step - global_position
	direction.y = 0.0
	var near := direction.length() < PATH_REACH
	direction = direction.normalized()
	if (leads_into_safe_zone(direction) and not SafeZone.covers(get_tree(), global_position)) or step == point and (near or _is_blocked(direction) or not can_step_toward(direction)):
		velocity.x = 0.0
		velocity.z = 0.0
		face_toward(point)
		return
	velocity.x = lerp(velocity.x, direction.x * speed, LERP_VAL)
	velocity.z = lerp(velocity.z, direction.z * speed, LERP_VAL)
	face_toward(step)

func is_moving() -> bool:
	var real := get_real_velocity()
	return Vector2(real.x, real.z).length() > MOVING_SPEED

func _next_step(point: Vector3) -> Vector3:
	if Engine.get_physics_frames() >= _repath_frame:
		_repath_frame = Engine.get_physics_frames() + REPATH_FRAMES + randi() % 6
		_find_path(point)
	if _path.is_empty():
		return point
	var end := _path[_path.size() - 1]
	if Vector2(end.x - point.x, end.z - point.z).length() + PATH_REACH >= horizontal_distance_to(point):
		return point
	while _path_index < _path.size() - 1 and horizontal_distance_to(_path[_path_index]) < PATH_REACH:
		_path_index += 1
	return _path[_path_index]

func _find_path(point: Vector3) -> void:
	var query := NavigationPathQueryParameters3D.new()
	query.map = get_world_3d().navigation_map
	query.start_position = global_position
	query.target_position = point
	query.path_search_max_distance = PATH_SEARCH
	query.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_NONE
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	_path = result.path
	_path_index = mini(1, _path.size() - 1)

func _is_blocked(direction: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	return test_move(global_transform.translated(Vector3.UP * STEP_HEIGHT), direction * BLOCK_REACH, hit) and not hit.get_collider() is Enemy

func spread_point(point: Vector3) -> Vector3:
	var mine := (global_position - point) * Vector3(1.0, 0.0, 1.0)
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var other := node as Enemy
		if other == null or other == self or global_position.distance_to(other.global_position) > SPREAD_REACH:
			continue
		var theirs := (other.global_position - point) * Vector3(1.0, 0.0, 1.0)
		var turn := theirs.signed_angle_to(mine, Vector3.UP)
		if theirs.length() < mine.length() and absf(turn) < deg_to_rad(SPREAD_ANGLE):
			var side := 1.0 if turn >= 0.0 else -1.0
			return point + theirs.normalized().rotated(Vector3.UP, side * deg_to_rad(SPREAD_ANGLE)) * attack_range * 0.9
	return point

func is_facing(point: Vector3) -> bool:
	var direction := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	return direction.length_squared() < 0.001 or (-global_basis.z).angle_to(direction) < deg_to_rad(STRIKE_ANGLE)

func should_turn_back() -> bool:
	if is_far_from_home() or not can_notice_target():
		return false
	var gap := (get_target().global_position - home_position) * Vector3(1.0, 0.0, 1.0)
	return gap.length() < leash_distance - HOME_MARGIN

func stop_moving() -> void:
	velocity.x = lerp(velocity.x, 0.0, LERP_VAL)
	velocity.z = lerp(velocity.z, 0.0, LERP_VAL)
	
func face_toward(point: Vector3) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), LERP_VAL)

func turn_toward(point: Vector3, degrees_per_second: float, delta: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), deg_to_rad(degrees_per_second) * delta)

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	if anim_player != null and anim_player.has_animation(anim):
		anim_player.play(anim, blend, speed)

func has_anim(anim: StringName) -> bool:
	return anim_player != null and anim_player.has_animation(anim)

func _on_hit_received(_damage: float) -> void:
	if is_alive() and state_machine.current_state.name != &"Stunned":
		state_machine.change_state(&"Hurt")

func stun_for(seconds: float) -> void:
	_stun_for = seconds
	state_machine.change_state(&"Stunned")

func next_stun_time() -> float:
	var seconds := _stun_for if _stun_for > 0.0 else stun_duration
	_stun_for = 0.0
	return seconds

func _on_hit_parried(_by: HurtboxComponent) -> void:
	if is_alive():
		state_machine.change_state(&"Stunned")
	
func _on_died() -> void:
	_pay_reward()
	state_machine.change_state(&"Dead")
	if enemy_id != &"":
		Missions.defeated(enemy_id)

func _pay_reward() -> void:
	Money.add(coin_reward)
	var dropped := drop_item_id != &"" and (Missions.is_collecting(drop_item_id) or randf() < drop_chance)
	var kept := dropped and Inventory.add(drop_item_id, 1)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if dropped and not kept and _keeps_drop():
		if hud != null:
			hud.say_later("Inventory full. %s waits until you have room" % Items.get_item(drop_item_id).display_name, false)
		return
	if hud != null:
		_show_reward(hud, drop_item_id if dropped else &"", kept)

func _show_reward(hud: CanvasLayer, item_id: StringName, kept: bool) -> void:
	hud.show_reward(coin_reward, item_id, kept)

## True if what did not fit in the bag is kept for the player until there is room
func _keeps_drop() -> bool:
	return false

func play_sound(sound: AudioStream) -> void:
	if sound != null:
		SpotSound.play_at(get_parent(), sound, global_position + Vector3.UP)

func _play_hurt_sound() -> void:
	if is_alive():
		play_sound(hurt_sound)

func play_death_sounds() -> void:
	for sound in death_sounds:
		var player := AudioStreamPlayer3D.new()
		player.stream = sound
		player.bus = &"SFX"
		get_parent().add_child(player)
		player.global_position = global_position + Vector3.UP
		player.finished.connect(player.queue_free)
		player.play()
