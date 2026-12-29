extends Prowler

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Look := preload("res://characters/enemies/onibi/onibi_look.gd")
const Ribbon := preload("res://assets/cave/spirit_ribbon.gd")
const Soul := preload("res://characters/enemies/onibi/spirit_soul.gd")
const EMBER := Color(0.55, 0.9, 1.0)
const EMBER_END := Color(0.2, 0.45, 0.9, 0.0)
const DODGE_REACH := 2.8
const DODGE_REST := 4.0
const FLOAT_SETTLE := 6.0
const FLOAT_LIMIT := 0.45
const SWIRL := Vector3(0.2, 0.1, 0.14)
const TRAIL_LIFE := 0.55
const TRAIL_WIDTH := 0.2
const TRAIL_STEP := 0.12
const TRAIL_REDRAW := 0.03
const TRAIL_PACE := 0.8
const BANK := 0.09
const BANK_LIMIT := 0.5
const RETREAT_NEAR := 4.0
const RETREAT_FAR := 8.0
const RETREAT_TURNS: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0]
const RETREAT_GAIN := 1.0
const RETREAT_OFF_PATH := 0.4
const RETREAT_CLEARANCE := 1.5
const RETREAT_FRAMES := 60
const HELPER_FLAME := 0.85
const AT_HIM := 0.25
const AHEAD := 0.7

@export var keep_min: float = 6.0
@export var keep_max: float = 10.0
@export var fireball_scene: PackedScene
@export var aim_height: float = 1.0
@export var float_speed: float = 1.1
@export var aim_drift: float = 0.9
@export var dodge_speed: float = 7.0
@export var dodge_seconds: float = 0.32
@export_range(0.0, 1.0) var dodge_chance: float = 0.45
@export var windup_grow: float = 0.5
@export var windup_glow: float = 3.0
@export var flicker_seconds: float = 0.3

@export_group("Shots")
@export var fireball_speed: float = 12.0
@export var slowest_fireball: float = 8.0
@export var flight_seconds: float = 0.7
@export var aim_lock: float = 0.15
@export var volley_weights: Vector3 = Vector3(0.55, 0.27, 0.18)
@export_range(0.0, 1.0) var ahead_chance: float = 0.45
@export var volley_gap: float = 2.4
@export var volley_reach: float = 4.5
@export_range(0.0, 45.0) var aim_error: float = 5.5

@export_group("Shot Sounds")
@export var warn_sound: AudioStream
@export var shot_sound: AudioStream

@onready var _flame: Node3D = $Flame
@onready var _model: Node3D = $Flame/Model
@onready var _model_rest: Basis = _model.basis
@onready var _light: OmniLight3D = $Flame/Light

var _flame_rest: Vector3
var _light_energy: float
var reload_left := 0.0
var _dodge_left := 0.0
var _dodge_rest := 0.0
var _dodge_way := Vector3.ZERO
var _float_time := 0.0
var _hover := Vector3.ZERO
var _pace := Vector3.ZERO
var _glow := 1.0
var _flicker_left := 0.0
var _snuffed := false
var _look: Look
var _ribbon: Ribbon
var retreat_spot: Vector3
var _retreat_until: int = 0
var volley := 1
var _volley_side := 1.0
var _error := 0.0
var _marks: Array[Vector3] = []
var _mark_speed := 0.0

func _ready() -> void:
	super._ready()
	_flame_rest = _flame.position
	_light_energy = _light.light_energy
	_float_time = randf() * 60.0
	_hover = _flame.global_position
	_look = Look.new()
	_look.model = _model
	_flame.add_child(_look)
	_ribbon = Ribbon.new()
	_ribbon.life = TRAIL_LIFE
	_ribbon.width = TRAIL_WIDTH
	_ribbon.step = TRAIL_STEP
	_ribbon.redraw = TRAIL_REDRAW
	add_child(_ribbon)

func _process(delta: float) -> void:
	_float(delta)
	if _snuffed:
		return
	var energy := _light_energy * _glow
	if _flicker_left > 0.0:
		_flicker_left -= delta
		energy *= randf_range(0.15, 1.8)
	_light.light_energy = energy

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	reload_left -= delta
	_dodge_left -= delta
	_dodge_rest -= delta

func _float(delta: float) -> void:
	_float_time += delta * float_speed
	var swirl := Vector3(sin(_float_time * 1.7) + 0.5 * sin(_float_time * 2.9 + 1.0), sin(_float_time * 2.3 + 2.0), cos(_float_time * 1.7) + 0.5 * cos(_float_time * 3.1)) * SWIRL
	var home := global_transform * _flame_rest
	var before := _hover
	_hover = home + (_hover.lerp(home + swirl, 1.0 - exp(-FLOAT_SETTLE * delta)) - home).limit_length(FLOAT_LIMIT)
	_flame.global_position = _hover
	_pace = _pace.lerp((_hover - before) / maxf(delta, 0.001), 1.0 - exp(-FLOAT_SETTLE * delta))
	_look.velocity = _pace
	if _pace.length() > TRAIL_PACE and not _snuffed:
		_ribbon.add_spot(_hover)
	var lean := _pace * global_basis * BANK
	_model.basis = Basis.from_euler(Vector3(clampf(lean.z, -BANK_LIMIT, BANK_LIMIT), 0.0, clampf(-lean.x, -BANK_LIMIT, BANK_LIMIT))) * _model_rest

func try_dodge() -> void:
	var player := get_player() as Player
	if _dodge_rest > 0.0 or player == null or distance_to_player() > DODGE_REACH or player.state_machine.current_state.name != &"Attack":
		return
	_dodge_rest = DODGE_REST
	if randf() > dodge_chance:
		return
	var away := ((global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	var side := 1.0 if randf() < 0.5 else -1.0
	for turn: float in [75.0, -75.0, 20.0]:
		_dodge_way = away.rotated(Vector3.UP, deg_to_rad(turn * side))
		if not test_move(global_transform.translated(Vector3.UP * STEP_HEIGHT), _dodge_way * dodge_speed * dodge_seconds) and can_step_toward(_dodge_way):
			_dodge_left = dodge_seconds
			play_sound(dash_sound)
			return

func is_dodging() -> bool:
	return _dodge_left > 0.0

func dodge() -> void:
	velocity.x = _dodge_way.x * dodge_speed
	velocity.z = _dodge_way.z * dodge_speed
	if get_player() != null:
		face_toward(get_player().global_position)

func pick_shot() -> void:
	var roll := randf() * (volley_weights.x + volley_weights.y + volley_weights.z)
	volley = 1 if roll < volley_weights.x else 2 if roll < volley_weights.x + volley_weights.y else 3
	_lead = aim_lead * (randf_range(AHEAD, 1.0) if randf() < ahead_chance else randf_range(0.0, AT_HIM))
	_marks.clear()
	_error = deg_to_rad(randf_range(-aim_error, aim_error))
	var walk := _drift.dot(_across())
	_volley_side = signf(walk) if absf(walk) > 0.5 and randf() < AHEAD else 1.0 if randf() < 0.5 else -1.0

func _across() -> Vector3:
	return ((get_player().global_position - global_position) * Vector3(1.0, 0.0, 1.0)).normalized().cross(Vector3.UP)

func can_target_escorts() -> bool:
	return false

func distance_to_player() -> float:
	return INF if player_is_down() else super.distance_to_player()

func set_windup(progress: float) -> void:
	var amount := clampf(progress, 0.0, 1.0)
	_flame.scale = Vector3.ONE * (1.0 + windup_grow * amount)
	_glow = lerpf(1.0, windup_glow, amount)
	_look.windup = amount
	if amount > 0.0 and volley > 1 and get_player() != null:
		var spots: Array[Vector3] = [_across() * _volley_side * HELPER_FLAME]
		if volley > 2:
			spots.append(-spots[0])
		_look.show_helpers(spots, amount)
	else:
		_look.show_helpers([], 0.0)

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

func lock_aim() -> void:
	_marks.clear()
	if get_player() == null:
		return
	var spot := get_player().global_position
	var gap := _flame.global_position.distance_to(spot)
	_mark_speed = clampf(gap / flight_seconds, slowest_fireball, fireball_speed)
	if volley == 1:
		var seconds := aim_lock + _flame.global_position.distance_to(aim_point(aim_lock + gap / _mark_speed)) / _mark_speed
		_marks = [aim_point(seconds)]
		return
	var side := _across() * _volley_side
	_marks = [spot, spot + side * clampf(_drift.dot(side) * (aim_lock + gap / _mark_speed), volley_gap, volley_reach)]
	if volley > 2:
		_marks.append(spot - side * volley_gap)

func has_aim() -> bool:
	return not _marks.is_empty()

func shoot() -> void:
	if get_player() == null or fireball_scene == null or player_calms_enemies():
		_marks.clear()
		return
	if not has_aim():
		lock_aim()
	play_attack_sound(shot_sound)
	var side := _across() * _volley_side * HELPER_FLAME
	for i in _marks.size():
		_throw([Vector3.ZERO, side, -side][i], _marks[i])
	_marks.clear()

func _throw(offset: Vector3, at: Vector3) -> void:
	var from := _flame.global_position + offset
	var way := (at + Vector3.UP * aim_height - from).normalized().rotated(Vector3.UP, _error)
	var fireball := fireball_scene.instantiate()
	(fireball.get_node(^"Stats") as StatsComponent).base_stats = stats.base_stats
	get_parent().add_child(fireball)
	fireball.launch(from, way * _mark_speed, _bodies_to_skip())
	Fx.burst(get_parent(), from + way * 0.35, 0.5, 0.25, 2.0)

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
