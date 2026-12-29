extends Node3D

const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const WedgeMarker := preload("res://characters/enemies/enma/wedge_marker.gd")
const Wedge := preload("res://characters/enemies/enma/fire/enma_wedge_fire.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const EDGE := 10.7
const RIM := 12.7
const INNER := 3.4
const PAIRS := 4
const HALF_ANGLE := PI / 8.0
const REST := 4.2
const WARN := 1.8
const BURN := 3.4
const BITE_EVERY := 0.8
const TALL := 1.6
const WALL := preload("res://systems/combat/ring_fire.gd")
const WALL_RADIUS := 11.4
const WALL_HEIGHT := 3.0
const WALL_THICK := 2.0
const WALL_FINEST := 4.2
const WALL_CLEAR := Vector2(1.5, 4.0)
const WALL_CLEAR_OUTSIDE := Vector2(2.5, 6.0)
const WEDGE_FLAMES := 24
const FLOOR_FADE := 0.4

var damage: float = 6.0
var edge_burns := false
var pair: int = -1
var hot := false

var _boss: EnmaBoss
var _time := 0.0
var _bite_wait := 0.0
var _marker: WedgeMarker
var _last_pair := -1
var _walls: Array[ShaderMaterial] = []

static func spawn(boss: EnmaBoss, center: Vector3, warning: float, bite: float) -> Node3D:
	var burning: Node3D = new()
	burning._boss = boss
	burning.damage = bite
	boss.get_parent().add_child(burning)
	burning.global_position = center
	if Wedge.Sim.can_run():
		Wedge.warm_up(Wedge.GRID, 2)
	burning._warn_edge(warning)
	return burning

func _warn_edge(seconds: float) -> void:
	_marker = WedgeMarker.new()
	add_child(_marker)
	_boss.keep_off_bodies(_marker)
	var rim := RingMarker.new()
	add_child(rim)
	_boss.keep_off_bodies(rim)
	rim.show_ring(EDGE, RIM, seconds, seconds + 0.3)
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(_light_edge)
	tween.tween_callback(rim.queue_free).set_delay(1.0)

func _light_edge() -> void:
	if not is_physics_processing():
		return
	edge_burns = true
	var wall := WALL.new()
	wall.radius = WALL_RADIUS
	wall.tall = WALL_HEIGHT
	wall.thick = WALL_THICK
	wall.finest = WALL_FINEST
	wall.clear = WALL_CLEAR
	wall.clear_outside = WALL_CLEAR_OUTSIDE
	wall.rise = 0.0
	add_child(wall)
	_walls.append(wall.material_override)
	create_tween().tween_method(_set_walls, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Spot.play_at(get_parent(), _boss.fire_sound, global_position)

func _set_walls(rise: float) -> void:
	for child in get_children():
		if child is WALL:
			child.fed = edge_burns
			child.rise = maxf(rise, 0.0)

func _physics_process(delta: float) -> void:
	_bite_wait -= delta
	if edge_burns and is_instance_valid(_boss) and _boss.is_fighting():
		_time += delta
		_turn_wheel()
	_bite()

func _turn_wheel() -> void:
	if pair < 0:
		if _time >= REST and not _boss.is_resting():
			_time = 0.0
			pair = _choose()
			hot = false
			_marker.show_wedges(INNER, EDGE, HALF_ANGLE, WARN, 0.2)
			_marker.rotation.y = pair * PI / PAIRS
	elif not hot:
		if _time >= WARN:
			_time = 0.0
			hot = true
			_burn_wedges()
	elif _time >= BURN:
		_time = 0.0
		_last_pair = pair
		pair = -1
		hot = false

func _choose() -> int:
	var free: Array[int] = []
	for i in PAIRS:
		if i != _last_pair and not _in_pair(_boss.global_position, i, 0.25):
			free.append(i)
	return free.pick_random()

func _burn_wedges() -> void:
	for side in 2:
		var turn := pair * PI / PAIRS + PI * side
		if Wedge.Sim.can_run():
			Wedge.burn(self, turn, Vector2(INNER, EDGE), HALF_ANGLE, BURN)
			continue
		var middle := Vector3.FORWARD.rotated(Vector3.UP, turn) * (INNER + EDGE) * 0.55
		var spots: Array[Vector3] = []
		for i in WEDGE_FLAMES:
			var away := sqrt(lerpf(INNER * INNER, EDGE * EDGE, (i + randf()) / WEDGE_FLAMES))
			spots.append(Vector3.FORWARD.rotated(Vector3.UP, turn + randf_range(-0.88, 0.88) * HALF_ANGLE) * away - middle)
		Flames.spawn(self, global_position + middle, spots, Vector2(0.8, 2.2), BURN, 1.5).set(&"ground_fade", FLOOR_FADE)
	Spot.play_at(get_parent(), _boss.fire_sound, global_position)

func _in_pair(point: Vector3, index: int, slack: float) -> bool:
	var off := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	var away := off.length()
	if away < INNER - slack or away > EDGE + slack:
		return false
	var line := Vector3.FORWARD.rotated(Vector3.UP, index * PI / PAIRS)
	return absf(off.normalized().cross(line).y) <= sin(HALF_ANGLE) + slack / away

func holds(point: Vector3, slack: float = 0.0, warned := false) -> bool:
	if absf(point.y - global_position.y) > TALL:
		return false
	var away := ((point - global_position) * Vector3(1.0, 0.0, 1.0)).length()
	if edge_burns and away >= EDGE - slack:
		return true
	return pair >= 0 and (hot or warned) and _in_pair(point, pair, slack)

func _bite() -> void:
	if _bite_wait > 0.0 or not is_instance_valid(_boss) or not _boss.is_fighting() or _boss.player_calms_enemies():
		return
	var player := _boss.get_player() as Player
	if player == null or not player.is_alive() or not player.is_on_floor() or not holds(player.global_position):
		return
	_bite_wait = BITE_EVERY
	var out := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	var from := out.normalized() if out.length() >= EDGE else Vector3.ZERO
	player.hurtbox.take_hit(damage, player.global_position + Vector3.UP + from, true)

func _enter_tree() -> void:
	Wedge.LiveFire.hold()

func _exit_tree() -> void:
	if Wedge.Sim.can_run():
		Wedge.Sim.drop_spare(Wedge.SOURCE)
	Wedge.LiveFire.let_go()

func put_out() -> void:
	set_physics_process(false)
	edge_burns = false
	pair = -1
	_marker.hide_marker()
	for child in get_children():
		if child is Flames:
			(child as Flames).put_out()
		elif child is Wedge:
			(child as Wedge).go_out()
		elif child is RingMarker:
			(child as RingMarker).hide_marker()
	var tween := create_tween()
	tween.tween_method(_set_walls, 1.0 if not _walls.is_empty() else 0.0, 0.0, 0.7)
	tween.tween_callback(queue_free).set_delay(0.3)
