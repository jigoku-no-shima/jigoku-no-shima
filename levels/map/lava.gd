extends Node3D

const Burn := preload("res://levels/map/lava_burn.gd")
const LOOK_EVERY := 12
const NEAR := 25.0
const BODY_RADIUS := 0.4
const BODY_HEIGHT := 1.5
const ROUND_REACH := 1.3
const MOST_STEP := 0.7
const RINGS: Array[float] = [8.5, 7.0, 10.0, 5.5]
const AROUND := 24
const FARTHEST_SEARCH := 24
const TRAIL := 40
const TRAIL_STEP := 1.5
const SHORE_GAP := 2.6
const WAY_ON := 12.0
const SIGHT := 12
const CLEAR_AHEAD := 3
const CHEST := 0.7

@export_range(0.0, 1.0) var damage_share: float = 0.35
@export var touch_height: float = 0.3
@export var boss_distance: float = 6.0

var _pools: Array[Dictionary] = []
var _player: Player
var _trail: Array[Vector3] = []
var _burn: Burn
var _ticks := 0


func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D and child.mesh is PlaneMesh:
			var size: Vector2 = child.mesh.size
			_pools.append({
				"rect": Rect2(Vector2(child.global_position.x, child.global_position.z) - size / 2.0, size),
				"y": child.global_position.y,
				"mesh": child,
			})


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_burn):
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	if not _player.is_alive():
		return
	var at := _player.global_position
	var pool := _pool_at(at)
	if not pool.is_empty() and at.y < pool.y + touch_height:
		if _trail.is_empty():
			_player.velocity = Vector3.ZERO
			_player.global_position = safe_spot(at, null)
			return
		_burn = Burn.start(self, _player, pool.mesh, damage_share)
		return
	_ticks += 1
	if _ticks % LOOK_EVERY == 0 and _player.is_on_floor() and (_trail.is_empty() or not _pool_at(at, NEAR).is_empty()):
		var ground := ground_at(at)
		if ground != Vector3.INF and (_trail.is_empty() or _trail[-1].distance_to(ground) > TRAIL_STEP):
			_trail.append(ground)
			if _trail.size() > TRAIL:
				_trail.pop_front()


func safe_spot(fell_at: Vector3, boss: Boss) -> Vector3:
	if boss != null:
		var spot := _spot_in_ring(fell_at, boss)
		if spot != Vector3.INF:
			return spot
	var narrow := Vector3.INF
	for i in range(_trail.size() - 1, -1, -1):
		var ground := ground_at(_trail[i])
		if ground == Vector3.INF:
			continue
		if _is_roomy(ground):
			return ground
		if narrow == Vector3.INF:
			narrow = ground
	for reach in range(2, FARTHEST_SEARCH):
		for i in AROUND:
			var ground := ground_at(fell_at + _side(i, AROUND) * reach + Vector3.UP * 1.5, 4.0)
			if ground == Vector3.INF:
				continue
			if _is_roomy(ground):
				return ground
			if narrow == Vector3.INF:
				narrow = ground
	return narrow if narrow != Vector3.INF else _player.respawn_position()


## The way to look from here: open ground ahead and the lava behind him
func way_out(spot: Vector3) -> Vector3:
	var away := Vector3.ZERO
	for i in AROUND:
		for far in range(1, SIGHT + 1):
			if _is_lava(spot + _side(i, AROUND) * far):
				away -= _side(i, AROUND) / far
				break
	var best := away if away != Vector3.ZERO else Vector3.FORWARD
	var most := -INF
	for i in AROUND:
		var side := _side(i, AROUND)
		var open := 0
		var at := spot
		while open < CLEAR_AHEAD:
			at = _step(at, at + side)
			if at == Vector3.INF:
				break
			open += 1
		var worth := open + side.dot(away.normalized()) * 5.0
		if worth > most:
			most = worth
			best = side
	return best


## Room to the lava on every side, and ground that leads on instead of a rock to be stuck on
func _is_roomy(ground: Vector3) -> bool:
	for i in AROUND:
		if _is_lava(ground + _side(i, AROUND) * SHORE_GAP) or _is_lava(ground + _side(i, AROUND) * SHORE_GAP * 0.5):
			return false
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var open: Array[Array] = [[Vector2i.ZERO, ground]]
	while not open.is_empty():
		var here: Array = open.pop_back()
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var cell: Vector2i = here[0] + side
			if seen.has(cell):
				continue
			seen[cell] = true
			var next := _step(here[1], Vector3(ground.x + cell.x, here[1].y, ground.z + cell.y))
			if next == Vector3.INF:
				continue
			if Vector2(cell).length() >= WAY_ON:
				return true
			open.append([cell, next])
	return false


## The ground at the end of one walked metre. INF if a wall, a drop or lava is in the way
func _step(from: Vector3, to: Vector3) -> Vector3:
	var ground := _floor_under(to, 1.0)
	if ground == Vector3.INF or absf(ground.y - from.y) > MOST_STEP or _is_lava(ground):
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * CHEST, ground + Vector3.UP * CHEST, _player.collision_mask, [_player.get_rid()])
	return ground if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else Vector3.INF


func _is_lava(at: Vector3) -> bool:
	var pool := _pool_at(at)
	if pool.is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, Vector3(at.x, pool.y - 6.0, at.z), _player.collision_mask, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.position.y < pool.y + touch_height


func _side(i: int, of: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, TAU * i / of)


func ground_at(spot: Vector3, drop := 1.0) -> Vector3:
	var middle := _floor_under(spot, drop)
	if middle == Vector3.INF:
		return Vector3.INF
	var pool := _pool_at(middle)
	if not pool.is_empty() and middle.y < pool.y + touch_height * 2.0:
		return Vector3.INF
	for i in 8:
		var side := _floor_under(middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * ROUND_REACH, 1.0)
		if side == Vector3.INF or absf(side.y - middle.y) > MOST_STEP:
			return Vector3.INF
	var body := CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = middle + Vector3.UP * (BODY_HEIGHT / 2.0 + 0.25)
	query.collision_mask = _player.collision_mask
	query.exclude = [_player.get_rid()]
	return middle if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() else Vector3.INF


func _floor_under(spot: Vector3, drop: float) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.2, spot + Vector3.DOWN * drop, _player.collision_mask, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y > 0.8 else Vector3.INF


func _spot_in_ring(fell_at: Vector3, boss: Boss) -> Vector3:
	var center := boss.arena.global_position
	for child in boss.arena.get_children():
		if child is CollisionShape3D:
			center = child.global_position
	center.y = boss.global_position.y
	var best := Vector3.INF
	var least := INF
	for ring in RINGS:
		for i in AROUND:
			var spot := center + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND) * ring
			var cost := spot.distance_to(fell_at) + (20.0 if _is_struck(boss, spot) else 0.0)
			if cost >= least or boss.horizontal_distance_to(spot) < boss_distance:
				continue
			var ground := ground_at(spot)
			if ground != Vector3.INF:
				best = ground
				least = cost
	return best


func _is_struck(boss: Boss, spot: Vector3) -> bool:
	return boss.has_method(&"threatens") and boss.call(&"threatens", spot, 1.0)


func _pool_at(at: Vector3, slack := 0.0) -> Dictionary:
	for pool in _pools:
		if (pool.rect as Rect2).grow(slack).has_point(Vector2(at.x, at.z)):
			return pool
	return {}
