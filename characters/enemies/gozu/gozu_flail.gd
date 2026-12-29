extends Node3D

enum Stage {GRIPPED, FALLING, STANDING, HELD}

const Chain := preload("res://characters/enemies/gozu/gozu_chain.gd")
const Cage := preload("res://characters/enemies/gozu/gozu_cage.gd")
const Rope := preload("res://characters/enemies/gozu/gozu_rope.gd")
const Fallen := preload("res://characters/enemies/gozu/gozu_fallen.gd")
const Scrape := preload("res://characters/enemies/gozu/gozu_scrape.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const RING := 0.62
const LINK_UP := 0.08
const LIE := 0.5
const ROPE := 1.35
const GRAVITY := 15.0
const BARS: Array[float] = [30.0, 60.0, 90.0, 120.0, 150.0, 180.0, -30.0, -60.0, -90.0, -120.0, -150.0]
const BAR_AT := 0.505
const CLOSE_HAND := 0.14
const SPARE := 5.0
const LOOP := 0.26
const LOOP_STEPS := 18
const LOOP_GAP := 0.045
const OFF_BODY := 0.6
const OFF_PLAYER := 0.95
const OUTLINE: Array[Vector2] = [Vector2(0.62, 0.08), Vector2(0.41, 0.34), Vector2(0.22, 0.55), Vector2(-0.1, 0.51), Vector2(-0.39, 0.47), Vector2(-0.5, 0.36)]
const NEAREST := 1.2
const MOST_BESIDE := 1.75
const LEAST_BESIDE := 0.3
const SWING_ROUND := 5.0
const FASTEST := 9.0
const PILLAR_ROOM := 1.05
const RATTLE_EVERY := 1.7
const SCRAPE_EVERY := 2.3
const HOP_EVERY := 1.9
const TAIL := 0.95
const SLIP := 0.55
const OPEN_HAND := 0.12
const CAST: Array[Array] = [[0.42, Vector3(-1.75, 0.75, 1.0)], [0.78, Vector3(-1.3, 1.45, 1.85)], [0.95, Vector3(-2.2, 1.8, 0.7)], [1.1, Vector3(-1.7, 1.95, -1.3)], [1.26, Vector3(-0.7, 1.7, -4.0)], [1.42, Vector3(0.0, 0.5, -6.95), true]]
const ROUND_AT := 0.8
const ROUND_TILL := 2.35
const ROUND: Array[Array] = [[0.8, 0.0], [1.25, 0.28], [1.75, 0.62], [2.35, 1.0]]
const ROUND_REACH := 1.95
const ROUND_HIGH := 2.85
const RISE: Array[Array] = [[0.42, Vector3(-1.45, 0.75, 1.35)], [0.8, Vector3(0.0, 2.85, 1.95)]]
const SMASH: Array[Array] = [[2.35, Vector3(0.0, 2.85, 1.95)], [2.55, Vector3(-0.35, 3.9, 0.85)], [2.68, Vector3(-0.35, 3.55, -1.35)]]
const SMASH_AT := 2.82
const HEAVE: Array[Array] = [[0.4, Vector3(-1.3, 0.55, 0.5)], [0.7, Vector3(-1.5, 1.7, 1.0)], [0.95, Vector3(-1.2, 3.5, 0.9)], [1.1, Vector3(-0.9, 4.0, 0.2)]]
const HEAVE_END: Array[Array] = [[1.2, Vector3(-0.4, 2.9, 0.78)], [1.27, Vector3(0.0, 0.42, 1.0), true]]
const FLING: Array[Array] = [[0.13, Vector3(-1.1, 0.95, -0.95)], [0.27, Vector3(-1.95, 1.25, -0.4)], [0.42, Vector3(-1.95, 0.7, 0.5)]]
const WHIRL_REACH: Array[Array] = [[0.0, 0.42], [0.45, 0.58], [0.95, 0.76], [1.15, 1.0]]
const WHIRL_LETS_GO := 2.04
const PULLS_AT: Dictionary[StringName, float] = {&"cast": 1.76, &"heave": 1.66, &"whirl": WHIRL_LETS_GO}
const PULL_LONG: Dictionary[StringName, float] = {&"cast": 1.15, &"heave": 0.95, &"whirl": 1.0}
const TICK := 1.0 / 120.0
const SKID := 13.0
const BOUNCE := 0.22
const LANDS_ON := 0.16
const HOPS := 2.2
const TOP_SPEED := 15.0
const SETTLED := 1.4
const SETTLES := 0.5
const NO_PULL := 0.35
const CHAIN_OFF := 0.56
const ARC := 0.25
const KNOCKS := 2.5
const PILLAR_TOP := 3.7
const FIST := 0.1
const END_TURNS := 0.6
const SAG_STEPS := 12

var boss: GozuBoss
var at: Vector3
var stage := Stage.GRIPPED
var held: bool:
	get:
		return stage == Stage.HELD

var _chain: Chain
var _tail: Chain
var _coil: Chain
var _rope := Rope.new()
var _scrape: Scrape
var _cage: MeshInstance3D
var _up := Vector3.UP
var _roof: Vector3
var _rest: Transform3D
var _bar: Vector3
var _low_grip := 0.0
var _out := ROPE
var _gathered := 0.0
var _coil_way := Vector3.DOWN
var _winding := -1.0
var _hand_was := Vector3.ZERO
var _start: Vector3
var _doing: BossAttack
var _dragged := 0.0
var _scraped := 0.0
var _hopped := 0.0
var _falling := 0.0
var _time := 0.0
var _flung := -1.0
var _waiting := false
var _touching := true
var _ground := 0.0
var _free := false
var _speed := Vector3.ZERO
var _held_out := 0.0
var _pulled_from := 0.0
var _pulling := -1.0
var _pull_long := 1.0
var _behind: Node3D
var _behind_side := 1.0
var _settling := 1.0
var _knocked := 0.0
var _was_at := 0.0
var _end := 1.0

static func grip(of: GozuBoss, mesh: Mesh, rest: Transform3D, roof: Vector3) -> Node3D:
	var flail: Node3D = new()
	flail.boss = of
	flail.at = rest * (Vector3.DOWN * RING)
	flail._up = rest.basis.y
	flail._rest = rest
	flail._roof = roof
	flail._ground = of.global_position.y
	of.get_parent().add_child(flail)
	flail._cage.mesh = mesh
	for part: GeometryInstance3D in [flail._cage, flail._chain, flail._tail, flail._coil]:
		part.layers = GozuBoss.BODY_LAYER
	flail._cage.global_transform = rest
	flail._find_bar(of.left_grip())
	return flail

func _init() -> void:
	process_priority = 10
	_cage = MeshInstance3D.new()
	add_child(_cage)
	_chain = Chain.new()
	add_child(_chain)
	_tail = Chain.new()
	add_child(_tail)
	_coil = Chain.new()
	add_child(_coil)
	_scrape = Scrape.new()
	add_child(_scrape)

func add_door(door: MeshInstance3D) -> void:
	var copy := MeshInstance3D.new()
	copy.mesh = door.mesh
	copy.transform = door.transform
	copy.layers = GozuBoss.BODY_LAYER
	_cage.add_child(copy)

func _find_bar(hand: Transform3D) -> void:
	var toward := _rest.basis.inverse() * (hand.origin - _rest.origin)
	_low_grip = clampf(toward.y, -0.95, -0.55)
	var wanted := rad_to_deg(atan2(toward.x, toward.z))
	var best := BARS[0]
	for bar in BARS:
		if absf(wrapf(bar - wanted, -180.0, 180.0)) < absf(wrapf(best - wanted, -180.0, 180.0)):
			best = bar
	_bar = Vector3(sin(deg_to_rad(best)), 0.0, cos(deg_to_rad(best)))

func _process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.is_inside_tree():
		return
	_time += delta
	var body := boss.get_global_transform_interpolated()
	var before := at
	match stage:
		Stage.GRIPPED:
			_hang_on_hand(body)
			return
		Stage.FALLING, Stage.STANDING:
			_fall_down(delta)
			_rope.step(delta, _ring(), _ground, body.origin, 0.55, _cage_under_chain())
			_tail.along(_rope.points)
			return
	var hand := body * boss.global_transform.affine_inverse() * boss.left_palm()
	_gathered = move_toward(_gathered, 1.0, delta / SLIP) if _winding < 0.0 else 0.0
	_ground = _ground_under(at)
	_knocked -= delta
	var local := _wanted(body, hand, delta)
	if local != Vector3.INF:
		_follow(body * local, before, delta)
		at.y = maxf(at.y, _ground + _low_edge())
		_falling = 0.0
		_lean(hand, delta)
	elif _free:
		_fly(hand, body, delta)
		_keep_off_player()
		_lean(hand, delta)
	else:
		_settling = move_toward(_settling, 1.0, delta / SETTLES)
		_drag(body, hand, delta)
		_keep_off_player()
	_place()
	var ring := _ring()
	var tail_from := _hang_chain(hand, ring)
	_hang_coil(hand, body, delta)
	_rope.length = move_toward(_rope.length, TAIL, delta * 3.4 / SLIP)
	_rope.step(delta, tail_from, _ground, body.origin, 0.5, _cage_under_chain())
	_tail.along(_rope.points)
	_feel(before, delta)

## The chain runs through his fist, so it leaves at one open end of it and its tail at the other. Says where the tail begins
func _hang_chain(hand: Vector3, ring: Vector3) -> Vector3:
	var through := boss.left_grip().basis.y
	var toward := (ring - hand).normalized()
	if through.dot(toward) * _end < -END_TURNS:
		_end = -_end
	var out := hand + through * _end * FIST
	var way := _way_round(hand, ring)
	var points := PackedVector3Array([hand - through * _end * FIST, hand, out])
	if way.size() > 2:
		points.append_array(way.slice(1))
	else:
		var sag := clampf(_out + 0.05 - hand.distance_to(ring), 0.0, 0.45)
		for i in SAG_STEPS:
			var share := (i + 1.0) / SAG_STEPS
			points.append(out.lerp(ring, share) + Vector3.DOWN * sag * 4.0 * share * (1.0 - share))
	_chain.along(points)
	return points[0]

func _lean(hand: Vector3, delta: float) -> void:
	var way := _way_round(hand, _ring())
	var pull := (way[-2] - at).normalized()
	var lying := clampf(1.0 - (at.y - _ground - LIE) / 0.5, 0.0, 1.0)
	_up = _up.slerp(pull.slerp(Vector3.UP, lying * 0.6), clampf(delta * 14.0, 0.0, 1.0)).normalized()

## Along the path of the attack. A pillar in the way stops the cage, only while he still winds up it slides past
func _follow(goal: Vector3, before: Vector3, delta: float) -> void:
	at = goal
	_speed = (at - before) / maxf(delta, 0.001)
	if boss.cage_attack_time() < 0.0:
		return
	var throws := boss.attack_anim != &"whirl" and boss.cage_attack_time() >= boss.current_attack.hit_start - 0.12
	for pillar: Node3D in _standing():
		if not throws:
			_push_off(pillar)
			continue
		var from := Vector2(before.x, before.z)
		var post := Vector2(pillar.global_position.x, pillar.global_position.z)
		var near := Geometry2D.get_closest_point_to_segment(post, from, Vector2(at.x, at.z))
		if at.y > pillar.global_position.y + PILLAR_TOP or near.distance_to(post) >= PILLAR_ROOM or from.distance_to(post) < PILLAR_ROOM - 0.02:
			continue
		var length := Vector2(at.x, at.z).distance_to(from)
		var share := clampf((from.distance_to(near) - sqrt(maxf(PILLAR_ROOM * PILLAR_ROOM - near.distance_squared_to(post), 0.0))) / maxf(length, 0.01), 0.0, 1.0)
		at = before.lerp(at, share)
		boss.cage_stopped()
		_let_fly()
		_push_off(pillar)
		_speed = _speed.limit_length(TOP_SPEED) * 0.25
		return

func _standing() -> Array:
	return boss.pillars.filter(func(pillar: Node3D) -> bool: return not pillar.broken)

## Holds the cage out of a pillar and takes the speed that goes into it
func _push_off(pillar: Node3D) -> void:
	var off := (at - pillar.global_position) * Vector3(1.0, 0.0, 1.0)
	if off.length() >= PILLAR_ROOM or off.length() < 0.01 or at.y > pillar.global_position.y + PILLAR_TOP:
		return
	var out := off.normalized()
	at += out * (PILLAR_ROOM - off.length())
	var into := -_speed.dot(out)
	if into <= 0.0:
		return
	_speed += out * into * 1.2
	if into > KNOCKS and _knocked <= 0.0:
		_knocked = 0.3
		boss.cage_knocks(pillar.global_position + out * 0.5 + Vector3.UP * (at.y - pillar.global_position.y), out, clampf(into / 12.0, 0.25, 1.0))

func _let_fly() -> void:
	_free = true
	_pulling = -1.0
	_held_out = 0.0

func _fly(hand: Vector3, body: Transform3D, delta: float) -> void:
	var seconds := boss.cage_attack_time()
	if _pulling < 0.0 and (seconds < 0.0 or seconds >= PULLS_AT.get(boss.attack_anim, 0.0)):
		_pulling = 0.0
		_pulled_from = _chain_long(_way_round(hand, _ring()))
		_pull_long = PULL_LONG.get(boss.attack_anim, NO_PULL)
		boss.play_soft(boss.chain_sound, 0.0)
	_held_out += delta
	if _pulling >= 0.0:
		_pulling += delta
	var line := lerpf(_pulled_from, ROPE, smoothstep(0.0, _pull_long, _pulling)) if _pulling >= 0.0 else INF
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, TICK)
		left -= step
		_move_free(hand, body, line, step)
	if _pulling >= _pull_long and (_speed.length() < SETTLED or _pulling > _pull_long + 0.6):
		_free = false
		_settling = 0.0
		_falling = 0.0

func _move_free(hand: Vector3, body: Transform3D, line: float, step: float) -> void:
	_speed.y -= GRAVITY * step
	at += _speed * step
	var floor_at := _ground + _low_edge()
	if at.y <= floor_at:
		at.y = floor_at
		_speed.y = -_speed.y * BOUNCE if _speed.y < -1.5 else 0.0
		var flat := _speed * Vector3(1.0, 0.0, 1.0)
		_speed -= flat.limit_length(SKID * step)
	var way := _way_round(hand, _ring())
	var over := _chain_long(way) - line
	if over > 0.0:
		var toward := (way[-2] - way[-1]).normalized()
		var along := _speed.dot(toward)
		at += toward * minf(over, TOP_SPEED * step)
		_speed += toward * maxf(minf(over / step, TOP_SPEED * 0.6) - along, 0.0)
	var off := (at - body.origin) * Vector3(1.0, 0.0, 1.0)
	if off.length() < NEAREST and off.length() > 0.01:
		var out := off.normalized()
		at += out * (NEAREST - off.length())
		_speed -= out * minf(_speed.dot(out), 0.0)
	for pillar: Node3D in _standing():
		_push_off(pillar)
	_speed = _speed.limit_length(TOP_SPEED)

func _chain_long(way: PackedVector3Array) -> float:
	var long := 0.0
	for i in way.size() - 1:
		long += way[i].distance_to(way[i + 1])
	return long

## From his hand to the ring, laid round a pillar that stands between. It stays on the side it began on
func _way_round(hand: Vector3, ring: Vector3) -> PackedVector3Array:
	var a := Vector2(hand.x, hand.z)
	var b := Vector2(ring.x, ring.z)
	var straight := PackedVector3Array([hand, ring])
	if not is_instance_valid(_behind) or _behind.broken:
		_behind = null
		for pillar: Node3D in _standing():
			var post := Vector2(pillar.global_position.x, pillar.global_position.z)
			if Geometry2D.get_closest_point_to_segment(post, a, b).distance_to(post) < CHAIN_OFF:
				_behind = pillar
				_behind_side = 1.0 if (b - a).cross(post - a) <= 0.0 else -1.0
				break
	if _behind == null:
		return straight
	var post := Vector2(_behind.global_position.x, _behind.global_position.z)
	var from := a - post
	var to := b - post
	var leaves := from.angle() + _behind_side * acos(clampf(CHAIN_OFF / from.length(), 0.0, 1.0))
	var comes := to.angle() - _behind_side * acos(clampf(CHAIN_OFF / to.length(), 0.0, 1.0))
	var round_it := wrapf((comes - leaves) * _behind_side, -PI, PI)
	if round_it <= 0.0:
		_behind = null
		return straight
	var points := PackedVector3Array([hand])
	var steps := ceili(round_it / ARC)
	for i in steps + 1:
		var share := float(i) / steps
		var edge := post + Vector2.from_angle(leaves + _behind_side * round_it * share) * CHAIN_OFF
		points.append(Vector3(edge.x, lerpf(hand.y, ring.y, lerpf(0.3, 0.7, share)), edge.y))
	points.append(ring)
	return points

func _keep_off_player() -> void:
	var player := boss.get_player()
	if player == null:
		return
	var off := (at - player.get_global_transform_interpolated().origin) * Vector3(1.0, 0.0, 1.0)
	if off.length() < OFF_PLAYER and off.length() > 0.01 and at.y < player.global_position.y + 1.8:
		at += off.normalized() * (OFF_PLAYER - off.length())

func _cage_under_chain() -> Vector3:
	return at if _up.y > 0.8 else Vector3.INF

func _ring() -> Vector3:
	return at + _up * (RING + LINK_UP)

func _place() -> void:
	var was := _cage.global_basis
	_cage.global_transform = Transform3D((Basis(Quaternion(was.y.normalized(), _up)) * was).orthonormalized(), at + _up * RING)

func _low_edge() -> float:
	var flat := sqrt(maxf(1.0 - _up.y * _up.y, 0.0))
	var most := 0.0
	for ring in OUTLINE:
		most = maxf(most, ring.y * flat - ring.x * _up.y)
	return most

func _ground_under(point: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.8, point + Vector3.DOWN * 3.0, 1, boss.bodies_to_skip())
	var hit := boss.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if not hit.is_empty() and hit.normal.y > 0.7 else boss.global_position.y

func _hang_on_hand(body: Transform3D) -> void:
	var hand := body * boss.global_transform.affine_inverse() * boss.left_grip()
	var up := hand.basis.y
	var toward := body.origin + Vector3.UP * (hand.origin.y - body.origin.y) - hand.origin
	toward = (toward - up * toward.dot(up)).normalized()
	var turned := Basis(up.cross(toward), up, toward) * Basis(Vector3.UP.cross(_bar), Vector3.UP, _bar).inverse()
	var held_at := Transform3D(turned, hand.origin - turned * (_bar * BAR_AT + Vector3.UP * _low_grip))
	var now := _rest.interpolate_with(held_at, smoothstep(0.0, CLOSE_HAND, _time))
	boss.haul(_rest.origin.y - now.origin.y)
	_cage.global_transform = now
	_up = now.basis.y
	at = now * (Vector3.DOWN * RING)
	_chain.along(PackedVector3Array([_roof, _ring()]))

func carry(by: Transform3D) -> void:
	at = by * at
	_up = by.basis * _up
	_speed = Vector3.ZERO
	_rope.carry(by)

func tear() -> void:
	stage = Stage.FALLING
	_falling = 0.0
	_rope.lay(_ring(), _roof)
	_chain.hide()
	_tail.show()

func _fall_down(delta: float) -> void:
	_up = _up.slerp(Vector3.UP, clampf(delta * 6.0, 0.0, 1.0)).normalized()
	if stage == Stage.FALLING:
		_falling += GRAVITY * delta
		at.y -= _falling * delta
		var floor_at := _ground + _low_edge()
		if at.y <= floor_at:
			at.y = floor_at
			if _falling > 2.5:
				boss.cage_landed(at + Vector3.DOWN * LIE, 1.0)
				_falling *= -0.22
			else:
				stage = Stage.STANDING
	_place()

func take() -> void:
	stage = Stage.HELD
	_chain.show()
	_waiting = true
	_out = boss.left_palm().distance_to(_ring())

func fling() -> void:
	_waiting = false
	_flung = 0.0
	_start = boss.global_transform.affine_inverse() * at

func wind_up() -> void:
	_winding = 0.0
	var hand := boss.left_palm()
	Fallen.drop(boss, hand, hand + Vector3.DOWN * LOOP * 4.0, 1.0, SPARE - LOOP * 4.0).let_go()
	_start = boss.global_transform.affine_inverse() * at

func _wanted(body: Transform3D, hand: Vector3, delta: float) -> Vector3:
	if _flung >= 0.0:
		_flung += delta
		if _flung <= FLING[-1][0]:
			_out = lerpf(_out, ROPE, smoothstep(0.0, FLING[-1][0], _flung))
			return _along([[0.0, _start]] + FLING, _flung)
		_out = ROPE
		_flung = -1.0
	elif _waiting:
		var under := hand + Vector3.DOWN * (_out + LINK_UP + RING)
		var held_low := under.y < _ground + _low_edge() + 0.02
		var goal := Vector3(at.x, under.y, at.z) if held_low else under
		return body.affine_inverse() * at.lerp(goal, 1.0 - exp(-12.0 * delta))
	elif _winding >= 0.0:
		_winding += delta
		return _overhead(_winding)
	var seconds := boss.cage_attack_time()
	if seconds < 0.0:
		_doing = null
		return Vector3.INF
	if _doing != boss.current_attack or seconds < _was_at:
		_doing = boss.current_attack
		_free = false
		_start = body.affine_inverse() * at
	_was_at = seconds
	if _free or seconds >= PULLS_AT[boss.attack_anim]:
		return Vector3.INF
	return _path(seconds, body, hand)

func _overhead(seconds: float) -> Vector3:
	if seconds < ROUND_AT:
		return _along([[0.0, _start]] + RISE, seconds)
	if seconds < ROUND_TILL:
		var turn := PI + TAU * 2.0 * _keyed_number(ROUND, seconds)
		return Vector3(-sin(turn) * ROUND_REACH, ROUND_HIGH, -cos(turn) * ROUND_REACH)
	return _along(SMASH + [[SMASH_AT, Vector3(0.0, 0.45, -GozuBoss.SMASH_AHEAD), true]], minf(seconds, SMASH_AT))

func _path(seconds: float, body: Transform3D, hand: Vector3) -> Vector3:
	var name_of := boss.current_attack.anim
	if name_of == &"whirl":
		if seconds >= WHIRL_LETS_GO - 0.02:
			_let_fly()
			return Vector3.INF
		var out := body.affine_inverse() * hand * Vector3(1.0, 0.0, 1.0)
		var rise := lerpf(LIE, 1.05, smoothstep(0.5, 1.0, seconds))
		var swung := out.normalized().rotated(Vector3.UP, -0.35 * smoothstep(0.7, 1.0, seconds)) * _keyed_number(WHIRL_REACH, seconds) * boss.whirl_reach + Vector3.UP * rise
		return _start.lerp(swung, smoothstep(0.0, 0.45, seconds))
	var keys: Array[Array] = [[0.0, _start]]
	if name_of == &"cast":
		keys.append_array(CAST)
	else:
		keys.append_array(HEAVE)
		for key in HEAVE_END:
			keys.append([key[0], (key[1] as Vector3) * Vector3(1.0, 1.0, -boss.pound_ahead)])
	if seconds <= keys[-1][0]:
		return _along(keys, seconds)
	_let_fly()
	_speed = Vector3(_speed.x, 0.0, _speed.z).limit_length(TOP_SPEED) * LANDS_ON + Vector3.UP * HOPS
	return Vector3.INF

func _along(keys: Array, seconds: float) -> Vector3:
	for i in range(1, keys.size()):
		if seconds <= keys[i][0]:
			var a: Vector3 = keys[i - 1][1]
			var b: Vector3 = keys[i][1]
			var length: float = keys[i][0] - keys[i - 1][0]
			var enters: bool = i > 1 and keys[i - 1].size() < 3
			var leaves: bool = i < keys.size() - 1 and keys[i].size() < 3
			var before: Vector3 = keys[i - 2][1] if enters else a if i == 1 else a * 2.0 - b
			var after: Vector3 = keys[i + 1][1] if leaves else b if i == keys.size() - 1 else b * 2.0 - a
			return a.cubic_interpolate_in_time(b, before, after, (seconds - keys[i - 1][0]) / length, length, keys[i - 2][0] - keys[i - 1][0] if enters else -length, keys[i + 1][0] - keys[i - 1][0] if leaves else length * 2.0)
	return Vector3.INF

func _hang_coil(hand: Vector3, body: Transform3D, delta: float) -> void:
	var left := SPARE * _gathered - maxf(hand.distance_to(_ring()) - ROPE, 0.0)
	_coil.visible = left > 0.3
	if not _coil.visible:
		return
	var side := -body.basis.x
	var goal := (_coil_way * LOOP - (hand - _hand_was) + Vector3.DOWN * 0.012).normalized()
	_coil_way = _coil_way.slerp(goal, 1.0 - exp(-20.0 * delta)).normalized()
	_coil_way = (_coil_way.lerp(Vector3.DOWN, 1.0 - exp(-5.0 * delta)) + side * 0.004).normalized()
	_hand_was = hand
	var out := (side - _coil_way * side.dot(_coil_way)).normalized()
	var across := out.cross(_coil_way)
	var points := PackedVector3Array()
	var turns := left / (TAU * LOOP)
	var steps := int(turns * LOOP_STEPS)
	for i in steps + 1:
		var a := TAU * i / LOOP_STEPS
		var wide := LOOP * (1.0 + 0.12 * sin(i * 0.9))
		points.append(_off_body(hand + _coil_way * (LOOP - wide * cos(a)) + across * wide * sin(a) + out * LOOP_GAP * (float(i) / LOOP_STEPS - turns * 0.3), body.origin))
	_coil.along(points)

func _keyed_number(keys: Array[Array], seconds: float) -> float:
	for i in range(1, keys.size()):
		if seconds <= keys[i][0]:
			return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], seconds))
	return keys[-1][1]

func _off_body(point: Vector3, body: Vector3) -> Vector3:
	var off := Vector2(point.x - body.x, point.z - body.z)
	if off.length() >= OFF_BODY or off.length() < 0.01:
		return point
	off = off.normalized() * OFF_BODY
	return Vector3(body.x + off.x, point.y, body.z + off.y)

func _drag(body: Transform3D, hand: Vector3, delta: float) -> void:
	var local := body.affine_inverse() * at
	var angle := atan2(-local.x, local.z)
	var away := maxf(Vector2(local.x, local.z).length(), 0.1)
	var goal := clampf(angle, LEAST_BESIDE, MOST_BESIDE)
	var turned := angle + clampf((goal - angle) * (1.0 - exp(-7.0 * delta)), -SWING_ROUND * delta * _settling, SWING_ROUND * delta * _settling)
	var spread := lerpf(away, maxf(away, NEAREST), 1.0 - exp(-10.0 * delta))
	var beside := body * Vector3(-sin(turned) * spread, 0.0, cos(turned) * spread)
	at = Vector3(beside.x, at.y, beside.z)
	var round_it := _way_round(hand, _ring())
	var way := ((round_it[-2] - _ring()) * Vector3(1.0, 0.0, 1.0)).normalized() * maxf(_chain_long(round_it) - absf(hand.y - _ring().y) * 0.3, 0.0)
	var slack := sqrt(maxf(ROPE * ROPE - pow(hand.y - _ring().y, 2.0), 0.04))
	if way.length() > slack:
		at += way.normalized() * minf((way.length() - slack) * (1.0 - exp(-15.0 * delta)), FASTEST * delta)
	for pillar: Node3D in boss.pillars:
		var off := (at - pillar.global_position) * Vector3(1.0, 0.0, 1.0)
		if not pillar.broken and off.length() < PILLAR_ROOM and off.length() > 0.01:
			at += off.normalized() * (PILLAR_ROOM - off.length()) * (1.0 - exp(-14.0 * delta))
	_falling += GRAVITY * delta
	at.y -= _falling * delta
	var toward := ((hand - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	_up = _up.slerp((toward * 0.95 + Vector3.UP * 0.3).normalized(), 1.0 - exp(-6.0 * delta)).normalized()
	var floor_at := _ground + _low_edge()
	if at.y <= floor_at:
		at.y = floor_at
		_falling = 0.0

func _feel(before: Vector3, delta: float) -> void:
	var moved := at - before
	var speed := moved * Vector3(1.0, 0.0, 1.0) / maxf(delta, 0.001)
	var touching := at.y - _ground - _low_edge() < 0.05
	if touching and not _touching and moved.y / maxf(delta, 0.001) < -2.0:
		boss.cage_landed(Vector3(at.x, _ground, at.z), 0.5)
	_touching = touching
	if touching:
		_scrape.rub(Vector3(at.x, _ground + 0.06, at.z) - _up * Vector3(0.3, 0.0, 0.3), speed)
	else:
		_scrape.rest()
	var far := Vector2(moved.x, moved.z).length()
	_dragged += far
	if _dragged > RATTLE_EVERY:
		_dragged = 0.0
		boss.play_soft(boss.chain_sound, 0.0)
	if not touching:
		return
	_scraped += far
	if _scraped > SCRAPE_EVERY:
		_scraped = 0.0
		Spot.play_at(boss.get_parent(), boss.scrape_sound, at, 45.0, -9.0)
	_hopped += far
	if _hopped > HOP_EVERY and speed.length() > 1.8 and boss.cage_attack_time() < 0.0:
		_hopped = 0.0
		_falling = -1.5

func smash() -> void:
	var hand := boss.left_palm()
	var door := _cage.get_child(0) as MeshInstance3D if _cage.get_child_count() > 0 else null
	Cage.shatter(get_parent(), _cage.global_transform, _cage.mesh, door, boss.global_position.y, -boss.global_basis.z * 1.6)
	var chain := Fallen.drop(boss, hand, _ring(), 1.0, 0.0, boss.left_palm)
	chain.create_tween().tween_callback(chain.let_go).set_delay(OPEN_HAND)
	queue_free()
