extends Enemy

const EMBER := Color(0.55, 0.9, 1.0)
const EMBER_END := Color(0.2, 0.45, 0.9, 0.0)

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

func _ready() -> void:
	super._ready()
	_flame_rest = _flame.position
	_light_energy = _light.light_energy
	_bob_time = randf() * TAU

func _process(delta: float) -> void:
	_bob_time += delta
	_flame.position = _flame_rest + Vector3.UP * sin(_bob_time * bob_speed) * bob_height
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
	var player := get_player() as Player
	if player != null and not player.is_alive():
		return INF
	return super.distance_to_player()

func set_windup(progress: float) -> void:
	var amount := clampf(progress, 0.0, 1.0)
	_flame.scale = Vector3.ONE * (1.0 + windup_grow * amount)
	_glow = lerpf(1.0, windup_glow, amount)

func away_point(from: Vector3) -> Vector3:
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = global_basis.z
	return global_position + away.normalized() * 3.0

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

func _bodies_to_skip() -> Array[RID]:
	var skip := _self_and_player()
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if node is CollisionObject3D:
			skip.append((node as CollisionObject3D).get_rid())
	return skip

func _on_hit_received(damage: float) -> void:
	_flicker_left = flicker_seconds
	super._on_hit_received(damage)

func _on_died() -> void:
	super._on_died()
	_snuff()

func _snuff() -> void:
	_snuffed = true
	set_windup(0.0)
	var seconds := maxf(death_pop_delay, 0.1)
	var tween := create_tween().set_parallel()
	tween.tween_property(_flame, ^"scale", Vector3.ONE * 0.05, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_light, ^"light_energy", 0.0, seconds).set_ease(Tween.EASE_IN)
	Sparks.burst(get_parent(), _flame.global_position, 40, 1.2, EMBER, EMBER_END, Vector3.ONE * 0.2, 1.5, 3.5, Vector3(0.0, 1.2, 0.0))
