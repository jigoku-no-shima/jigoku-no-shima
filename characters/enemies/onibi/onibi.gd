extends Enemy

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Look := preload("res://characters/enemies/onibi/onibi_look.gd")
const Soul := preload("res://characters/enemies/onibi/spirit_soul.gd")
const EMBER := Color(0.55, 0.9, 1.0)
const EMBER_END := Color(0.2, 0.45, 0.9, 0.0)
const RETREAT_NEAR := 4.0
const RETREAT_FAR := 8.0
const RETREAT_TURNS: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0]
const RETREAT_GAIN := 1.0
const RETREAT_OFF_PATH := 0.4
const RETREAT_CLEARANCE := 1.5
const RETREAT_FRAMES := 60

@export var keep_min: float = 6.0
@export var keep_max: float = 10.0
@export var fireball_scene: PackedScene
@export var fireball_speed: float = 6.0
@export var aim_height: float = 1.0
@export var bob_height: float = 0.15
@export var bob_speed: float = 2.5
@export var windup_grow: float = 0.5
@export var windup_glow: float = 3.0
@export var flicker_seconds: float = 0.3

@onready var _flame: Node3D = $Flame
@onready var _light: OmniLight3D = $Flame/Light

var _flame_rest: Vector3
var _light_energy: float
var _bob_time := 0.0
var _glow := 1.0
var _flicker_left := 0.0
var _snuffed := false
var _look: Look
var retreat_spot: Vector3
var _retreat_until: int = 0

func _ready() -> void:
	super._ready()
	_flame_rest = _flame.position
	_light_energy = _light.light_energy
	_bob_time = randf() * TAU
	_look = Look.new()
	_look.model = $Flame/Model
	_flame.add_child(_look)

func _process(delta: float) -> void:
	_bob_time += delta
	_flame.position = _flame_rest + Vector3.UP * sin(_bob_time * bob_speed) * bob_height
	_look.velocity = velocity
	if _snuffed:
		return
	var energy := _light_energy * _glow
	if _flicker_left > 0.0:
		_flicker_left -= delta
		energy *= randf_range(0.15, 1.8)
	_light.light_energy = energy

func can_target_escorts() -> bool:
	return false

func distance_to_player() -> float:
	return INF if player_is_down() else super.distance_to_player()

func set_windup(progress: float) -> void:
	var amount := clampf(progress, 0.0, 1.0)
	_flame.scale = Vector3.ONE * (1.0 + windup_grow * amount)
	_glow = lerpf(1.0, windup_glow, amount)
	_look.windup = amount

func find_retreat(from: Vector3) -> bool:
	if Engine.get_physics_frames() < _retreat_until and horizontal_distance_to(retreat_spot) > PATH_REACH:
		return true
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = global_basis.z
	away = away.normalized()
	for turn in RETREAT_TURNS:
		var far := RETREAT_FAR if absf(turn) > 90.0 else RETREAT_NEAR
		if _can_retreat(away.rotated(Vector3.UP, deg_to_rad(turn)) * far, from):
			return true
	return false

func _can_retreat(step: Vector3, from: Vector3) -> bool:
	var spot := global_position + step
	var paths := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(paths) > 0:
		var near := NavigationServer3D.map_get_closest_point(paths, spot)
		if near != Vector3.ZERO and near.distance_to(spot) > step.length() * RETREAT_OFF_PATH:
			return false
	_find_path(spot)
	if _path.is_empty():
		_path = [global_position, spot]
		if _is_blocked(step.normalized()):
			return false
	var end := _path[_path.size() - 1]
	if end.distance_to(spot) > step.length() * RETREAT_OFF_PATH or end.distance_to(from) < global_position.distance_to(from) + RETREAT_GAIN:
		return false
	if Vector2(end.x - home_position.x, end.z - home_position.z).length() > leash_distance - 1.0:
		return false
	var walk := 0.0
	for i in _path.size() - 1:
		walk += _path[i].distance_to(_path[i + 1])
		if Geometry3D.get_closest_point_to_segment(from, _path[i], _path[i + 1]).distance_to(from) < minf(RETREAT_CLEARANCE, global_position.distance_to(from) - 0.1):
			return false
	if walk > step.length() * 1.5:
		return false
	retreat_spot = end
	_retreat_until = Engine.get_physics_frames() + RETREAT_FRAMES
	_repath_frame = 0
	return true

func shoot() -> void:
	var player := get_player()
	if player == null or fireball_scene == null or player_calms_enemies():
		return
	var from := _flame.global_position
	var to := player.global_position + Vector3.UP * aim_height
	var fireball := fireball_scene.instantiate()
	(fireball.get_node(^"Stats") as StatsComponent).base_stats = stats.base_stats
	get_parent().add_child(fireball)
	fireball.launch(from, (to - from).normalized() * fireball_speed, _bodies_to_skip())
	Fx.burst(get_parent(), from + (to - from).normalized() * 0.35, 0.5, 0.25, 2.0)

func _bodies_to_skip() -> Array[RID]:
	var skip := _self_and_player()
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if node is CollisionObject3D:
			skip.append((node as CollisionObject3D).get_rid())
	return skip

func _on_hit_received(damage: float) -> void:
	_flicker_left = flicker_seconds
	_look.hit()
	if is_alive():
		Sparks.burst(get_parent(), _flame.global_position, 10, 0.5, EMBER, EMBER_END, Vector3.ONE * 0.15, 1.5, 3.0, Vector3(0.0, 1.2, 0.0))
	super._on_hit_received(damage)

func _on_died() -> void:
	super._on_died()
	_snuff()

func _snuff() -> void:
	_snuffed = true
	set_windup(0.0)
	var seconds := maxf(death_pop_delay, 0.1)
	var swell := seconds * 0.3
	var tween := create_tween().set_parallel()
	tween.tween_property(_flame, ^"scale", Vector3.ONE * 1.25, swell).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_light, ^"light_energy", _light_energy * 2.0, swell)
	tween.chain().tween_property(_flame, ^"scale", Vector3.ONE * 0.05, seconds - swell).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_light, ^"light_energy", 0.0, seconds - swell).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_look.die(seconds)
	var soul := Soul.new()
	soul.source = _flame
	soul.delay = seconds
	get_parent().add_child(soul)
	soul.global_position = _flame.global_position
	Sparks.burst(get_parent(), _flame.global_position, 40, 1.2, EMBER, EMBER_END, Vector3.ONE * 0.2, 1.5, 3.5, Vector3(0.0, 1.2, 0.0))
