class_name Prowler
extends Enemy

const MATE_REACH := 12.0
const DRIFT_SETTLE := 0.12
const REPEAT_WEIGHT := 0.35
const MATE_ANGLE := 85.0
const VIEW_ANGLE := 65.0
const CLOSING := 0.6
const BACKING := 1.5
const LEVEL := 1.2
const GROUND_STEP := 0.4
const TALLEST_STEP := 0.6

@export var attacks: Array[EnemyAttack] = []
@export var tongue: BoneShapes
@export var eyes: MeshInstance3D
@export_range(0.0, 1.0) var aim_lead: float = 1.0
@export var turn_gap: float = 0.4
@export var open_time: float = 0.0
@export var open_speed: float = 1.2

@export_group("Prowl")
@export var prowl_range: float = 3.0
@export var prowl_speed: float = 1.8
@export var prowl_feet_speed: float = 1.2
@export var prowl_time: Vector2 = Vector2(0.6, 1.4)
@export var hurt_wait: Vector2 = Vector2(0.2, 0.6)
@export var prowl_left: StringName = &"prowl_l"
@export var prowl_right: StringName = &"prowl_r"
@export_range(0.0, 90.0) var prowl_turn: float = 0.0
@export var run_range: float = 6.0
@export var close_range: float = 1.7

@export_group("Dash")
@export var dash_anim: StringName = &"run"
@export var dash_speed: float = 5.0
@export var dash_anim_speed: float = 1.0

@export_group("Sound")
@export var dash_sound: AudioStream

@onready var _hit_shape: CollisionShape3D = $HitboxComponent/CollisionShape3D

var current_attack: EnemyAttack
var busy := false
var _turn_left := 0.0
var _last_attack: EnemyAttack
var _drift := Vector3.ZERO
var _lead := 0.0
var _shapes: Dictionary[EnemyAttack, Shape3D] = {}
var _attack_audio: AudioStreamPlayer3D

func _ready() -> void:
	super._ready()
	for attack in attacks:
		if not has_anim(attack.anim):
			push_error("%s: no animation %s for its attacks" % [name, attack.anim])

func _physics_process(delta: float) -> void:
	_turn_left = maxf(_turn_left - delta, 0.0)
	var body := get_target() as CharacterBody3D
	var moving := body.velocity * Vector3(1.0, 0.0, 1.0) if body != null else Vector3.ZERO
	_drift = _drift.lerp(moving, 1.0 - exp(-delta / DRIFT_SETTLE))

func aim_point(seconds: float) -> Vector3:
	var target := get_target()
	return target.global_position + _drift * maxf(seconds, 0.0) * _lead if target != null else global_position - global_basis.z

func choose_attack(distance: float = -1.0) -> EnemyAttack:
	var total := 0.0
	var weights: Array[float] = []
	for attack in attacks:
		var fits := distance < 0.0 or (distance >= attack.min_distance and distance <= attack.max_distance)
		weights.append(attack.weight * (REPEAT_WEIGHT if attack == _last_attack else 1.0) if fits else 0.0)
		total += weights[-1]
	var roll := randf() * total
	for i in attacks.size():
		roll -= weights[i]
		if weights[i] > 0.0 and roll <= 0.0:
			return attacks[i]
	return null

func use_attack(attack: EnemyAttack) -> void:
	current_attack = attack
	_last_attack = attack
	_lead = randf() * aim_lead
	attack_anim = attack.anim
	attack_duration = attack.when(attack.duration)
	attack_hit_start = attack.when(attack.hit_start)
	attack_hit_end = attack.when(attack.hit_end)
	hitbox.damage_override = attack.damage
	hitbox.unblockable = attack.unblockable
	_hit_shape.disabled = attack.uses_tongue
	if attack.uses_tongue:
		return
	if not _shapes.has(attack):
		_shapes[attack] = attack.make_shape()
	_hit_shape.shape = _shapes[attack]
	_hit_shape.position = attack.shape_position()

func can_turn_to(attack: EnemyAttack) -> bool:
	var toward := (get_target().global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return rad_to_deg((-global_basis.z).angle_to(toward)) <= maxf(attack.turn_rate * attack.when(attack.turn_time()) * 0.7, STRIKE_ANGLE)

func mates() -> Array[Prowler]:
	var found: Array[Prowler] = []
	var target := get_target()
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var other := node as Prowler
		if other != null and _is_mate(other, target):
			found.append(other)
	return found

func _is_mate(other: Prowler, target: Node3D) -> bool:
	return other != self and global_position.distance_to(other.global_position) < MATE_REACH and other.is_fighting() and other.get_target() == target

func is_fighting() -> bool:
	return is_alive() and state_machine.current_state != null and state_machine.current_state.name in [&"Chase", &"Attack", &"Feed", &"Hurt"]

func holds_turn() -> bool:
	return busy or _turn_left > 0.0

func end_turn() -> void:
	busy = false
	_turn_left = turn_gap

func is_my_turn() -> bool:
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var other := node as Prowler
		if other != null and other.holds_turn() and _is_mate(other, get_target()):
			return false
	return true

func mate_turn(point: Vector3) -> float:
	var mine := (global_position - point) * Vector3(1.0, 0.0, 1.0)
	var closest := PI
	var away := 0.0
	for other in mates():
		var turn := ((other.global_position - point) * Vector3(1.0, 0.0, 1.0)).signed_angle_to(mine, Vector3.UP)
		if absf(turn) < minf(closest, deg_to_rad(MATE_ANGLE)):
			closest = absf(turn)
			away = 1.0 if turn >= 0.0 else -1.0
	return away

func view_turn(point: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null or get_target() != get_player():
		return 0.0
	var behind := (camera.global_position - point) * Vector3(1.0, 0.0, 1.0)
	var turn := behind.signed_angle_to((global_position - point) * Vector3(1.0, 0.0, 1.0), Vector3.UP)
	if absf(turn) > deg_to_rad(VIEW_ANGLE):
		return 0.0
	return 1.0 if turn >= 0.0 else -1.0

func strafe(point: Vector3, side: float, speed: float, keep: float = prowl_range) -> bool:
	if not is_on_floor():
		return true
	var toward := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	var gap := toward.length()
	toward = toward.normalized()
	var way := (toward.cross(Vector3.UP) * side + toward * clampf(gap - keep, -BACKING, CLOSING)).normalized()
	var free := not _is_blocked(way) and can_step_toward(way)
	var step := way * speed if free else Vector3.ZERO
	velocity.x = lerpf(velocity.x, step.x, LERP_VAL)
	velocity.z = lerpf(velocity.z, step.z, LERP_VAL)
	face_toward(global_position + toward.slerp(way, prowl_turn / 90.0))
	return free

func has_way(point: Vector3) -> bool:
	if absf(point.y - global_position.y) > LEVEL:
		return false
	var step := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	step = step.limit_length(maxf(step.length() - close_range, 0.0))
	var hit := KinematicCollision3D.new()
	return not test_move(global_transform.translated(Vector3.UP * STEP_HEIGHT), step, hit) or hit.get_collider() is Enemy or hit.get_collider() == get_target()

## True if it stands at the target's height or the ground slopes there, so an attack can reach
func is_level(point: Vector3) -> bool:
	var rise := absf(point.y - global_position.y)
	if rise <= LEVEL:
		return true
	var flat := horizontal_distance_to(point)
	if rise > LEVEL + flat:
		return false
	var steps := ceili(flat / GROUND_STEP)
	var last := global_position.y
	for i in range(1, steps + 1):
		var at := global_position.lerp(point, float(i) / steps)
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * (LEVEL + rise), collision_mask, _self_and_player())
		var ground := get_world_3d().direct_space_state.intersect_ray(query)
		if ground.is_empty() or absf(ground.position.y - last) > TALLEST_STEP:
			return false
		last = ground.position.y
	return point.y - last <= LEVEL

func set_warning(amount: float) -> void:
	if eyes != null:
		eyes.set_instance_shader_parameter(&"flare", amount)

func play_attack_sound(sound: AudioStream) -> void:
	if sound == null:
		return
	if _attack_audio == null:
		_attack_audio = AudioStreamPlayer3D.new()
		_attack_audio.bus = &"SFX"
		_attack_audio.position = Vector3.UP
		add_child(_attack_audio)
	_attack_audio.stream = sound
	_attack_audio.play()

func stop_attack_sound() -> void:
	if _attack_audio != null:
		_attack_audio.stop()

func is_striking() -> bool:
	var state := state_machine.current_state
	return state.name == &"Attack" and float(state.get(&"_elapsed")) < attack_hit_end

func _on_hit_received(damage: float) -> void:
	if is_alive() and current_attack != null and is_striking() and current_attack.unshaken:
		return
	busy = false
	super._on_hit_received(damage)
