extends RefCounted

const CAGE_WIDE := 0.85
const HIM_WIDE := 1.2
const HIM_HIGH := 3.2
const HERO_WIDE := 0.45
const HERO_HIGH := 1.9
const BALL := 0.3
const STEP := 0.15
const STEP_ASIDE := 0.95
const CLEAR := 2.1
const SCENE_LAYER := 1 << 30
const HERO_ROUND := 0.32
const HERO_MIDDLE := 0.62
const PAST_HIM := 0.9
const UNDER_CAGE := 1.75
const PAST_CAGE := 1.0
const DETOUR := 8.0

var _boss: GozuBoss
var _bodies: Array[StaticBody3D] = []

func _init(boss: GozuBoss) -> void:
	_boss = boss

## True if nothing hangs or stands between the eye and this point on him or on a cage
func sees(eye: Vector3, point: Vector3, looked_at: Node3D = null) -> bool:
	var query := PhysicsRayQueryParameters3D.create(eye, point, 1, _boss._no_walls())
	query.hit_from_inside = true
	if not _boss.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	for cage: Node3D in _hanging():
		if cage != looked_at and _off_line(cage.center(), eye, point) < CAGE_WIDE:
			return false
	if looked_at != _boss and _stands_in(eye, point, _boss.global_position, HIM_WIDE, HIM_HIGH):
		return false
	var hero := _boss.get_player()
	return hero == null or not _stands_in(eye, point, hero.global_position, HERO_WIDE, HERO_HIGH)

## True if a camera can fly straight from here to there and touch nothing
func way_is_free(from: Vector3, to: Vector3) -> bool:
	if not _is_open(from, to, BALL) or _stands_in(from, to, _boss.global_position, HIM_WIDE + BALL, HIM_HIGH + BALL):
		return false
	var hero := _boss.get_player()
	if hero != null and _stands_in(from, to, hero.global_position, HERO_WIDE + BALL, HERO_HIGH + BALL):
		return false
	return _hanging().all(func(cage: Node3D) -> bool: return _off_line(cage.center(), from, to) > CAGE_WIDE + BALL)

## The shortest side step after which no cage hangs in front of his face
func step_clear(from: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var most := _cage_room(from)
	for i in 12:
		var step := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * STEP_ASIDE
		var room := _cage_room(from + step)
		if most < CLEAR and room > most and _is_open(from + Vector3.UP * 1.3, from + step + Vector3.UP * 1.3, HIM_WIDE * 0.7):
			most = room
			best = step
	return best

## The nearest place this far off his way from here to there, with no wall, pillar or cage between. Where the hero is if none
func clear_spot(hero: Vector3, here: Vector3, there: Vector3, room: float) -> Vector3:
	var best := hero
	var least := INF
	for from: Vector3 in [here, there]:
		var out := ((hero - from) * Vector3(1.0, 0.0, 1.0)).normalized()
		if out == Vector3.ZERO:
			out = -_boss.global_basis.z
		for i in 24:
			var spot := from + out.rotated(Vector3.UP, TAU * i / 24.0) * room
			spot.y = hero.y
			var cost := off_way(spot, spot, hero)
			if cost >= least or off_way(here, there, spot) < room - 0.02:
				continue
			cost += DETOUR if off_way(hero, spot, here) < minf(PAST_HIM, off_way(hero, hero, here) - 0.05) else 0.0
			for cage: Node3D in _hanging():
				cost += DETOUR if off_way(spot, spot, cage.global_position) < UNDER_CAGE else 0.0
			if is_instance_valid(_boss.flail):
				cost += DETOUR if off_way(hero, spot, _boss.flail.at) < PAST_CAGE else 0.0
			if cost < least and _is_open(hero + Vector3.UP * HERO_MIDDLE, spot + Vector3.UP * HERO_MIDDLE, HERO_ROUND, _boss._self_and_player()):
				least = cost
				best = spot
	return best

func stands_free(spot: Vector3) -> bool:
	return _is_open(spot + Vector3.UP * 1.0, spot + Vector3.UP * 1.9, 0.62, _boss._self_and_player())

func off_way(from: Vector3, to: Vector3, point: Vector3) -> float:
	var at := Vector2(point.x, point.z)
	return Geometry2D.get_closest_point_to_segment(at, Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(at)

func _cage_room(at: Vector3) -> float:
	var room := CLEAR
	for cage: Node3D in _hanging():
		room = minf(room, GozuBoss.horizontal_distance_between(cage.global_position, at))
	return room

func _is_open(from: Vector3, to: Vector3, radius: float, skip: Array[RID] = _boss._no_walls()) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.exclude = skip
	query.transform.origin = from
	query.motion = to - from
	var space := _boss.get_world_3d().direct_space_state
	return space.cast_motion(query)[0] == 1.0 and space.intersect_shape(query, 1).is_empty()

func is_room(eye: Vector3) -> bool:
	return way_is_free(eye, eye + Vector3.UP * 0.01)

func _hanging() -> Array:
	return _boss.cages.filter(func(cage: Node3D) -> bool: return not cage.down)

func _off_line(point: Vector3, from: Vector3, to: Vector3) -> float:
	return Geometry3D.get_closest_point_to_segment(point, from, to).distance_to(point)

func _stands_in(from: Vector3, to: Vector3, feet: Vector3, wide: float, high: float) -> bool:
	var count := ceili(from.distance_to(to) / STEP)
	for i in count + 1:
		var at := from.lerp(to, float(i) / maxi(count, 1)) - feet
		if at.y > 0.0 and at.y < high and Vector2(at.x, at.z).length() < wide:
			return true
	return false

## Solid only for the scene camera, so its flights go round him and his cages
func block_flights(on: bool) -> void:
	if _bodies.is_empty() and on:
		var round_him := CapsuleShape3D.new()
		round_him.radius = 0.9
		round_him.height = HIM_HIGH
		_add_body(_boss, round_him, Vector3.UP * HIM_HIGH * 0.5)
		for cage: Node3D in _boss.cages:
			var round_cage := SphereShape3D.new()
			round_cage.radius = CAGE_WIDE
			_add_body(cage, round_cage, cage.CENTER)
	for body in _bodies:
		body.collision_layer = SCENE_LAYER if on else 0

func _add_body(under: Node3D, shape: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var part := CollisionShape3D.new()
	part.shape = shape
	body.add_child(part)
	body.position = at
	under.add_child(body)
	_bodies.append(body)
