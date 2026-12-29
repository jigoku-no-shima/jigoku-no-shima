extends RefCounted
## The snapped halves of the seal's ropes: they fall, lie against the arch and the ground and never go through either

const NODES := 14
const HALF_SPAN := 4.35
const STEP := 1.0 / 120.0
const ROUNDS := 14
const THICK: Array[float] = [0.15, 0.09, 0.09]
const LINES: Array[Vector3] = [Vector3(3.95, 0.5, -0.37), Vector3(0.99, 0.12, -0.24), Vector3(0.54, 0.08, -0.51)]
const DRAG := 0.7
const GRIP := 0.12
const FIXED := 2

var spots := PackedVector3Array()

var _place: Transform3D
var _space: PhysicsDirectSpaceState3D
var _last := PackedVector3Array()
var _lengths := PackedFloat32Array()
var _loose: Array[bool] = [false, false, false]
var _ball := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _owed := 0.0


func _init(place: Transform3D, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> void:
	_place = place
	_space = space
	_query.shape = _ball
	_query.collision_mask = 1
	_query.exclude = skip
	for rope in LINES.size():
		for way: float in [-1.0, 1.0]:
			for i in NODES:
				spots.append(_rest(rope, way * HALF_SPAN * (1.0 - float(i) / (NODES - 1))))
	_last = spots.duplicate()
	for i in spots.size():
		_lengths.append(0.0 if i % NODES == 0 else spots[i].distance_to(spots[i - 1]))


static func _rest(rope: int, x: float) -> Vector3:
	return Vector3(x, LINES[rope].x + LINES[rope].y * pow(x / HALF_SPAN, 2.0), LINES[rope].z)


func snap(rope: int, bulge: float) -> void:
	_loose[rope] = true
	for half in 2:
		var first := (rope * 2 + half) * NODES
		for i in NODES:
			var reach := float(i) / (NODES - 1)
			spots[first + i].z += bulge * (1.0 - pow(1.0 - reach, 2.0))
			_last[first + i] = spots[first + i] - Vector3((-1.0 if half == 0 else 1.0) * 1.6, 0.7, 1.1) * reach * reach * STEP


func spot(rope: int, x: float) -> Vector3:
	var along := (1.0 - absf(x) / HALF_SPAN) * (NODES - 1)
	var first := (rope * 2 + (0 if x < 0.0 else 1)) * NODES
	var i := clampi(int(along), 0, NODES - 2)
	return spots[first + i].lerp(spots[first + i + 1], along - i)


## Only what the fire has left: eaten is how far it has come from the middle, for each rope
func tick(delta: float, eaten: Vector3) -> void:
	_owed = minf(_owed + delta, 0.1)
	while _owed >= STEP:
		_owed -= STEP
		for rope in LINES.size():
			if _loose[rope] and eaten[rope] < HALF_SPAN:
				var left := clampi(ceili((1.0 - eaten[rope] / HALF_SPAN) * (NODES - 1)) + 1, FIXED, NODES)
				for half in 2:
					_fall((rope * 2 + half) * NODES, left, THICK[rope])


func _fall(first: int, count: int, thick: float) -> void:
	var from := spots.slice(first, first + count)
	for i in range(1, count):
		var at := spots[first + i]
		spots[first + i] = at + (at - _last[first + i]) * (1.0 - DRAG * STEP) + Vector3(0.0, -9.8 * STEP * STEP, 0.0)
	for turn in ROUNDS:
		for i in range(1, count):
			_hold(first + i - 1, first + i, _lengths[first + i], i == 1, false)
		for i in range(2, count):
			_hold(first + i - 2, first + i, (_lengths[first + i] + _lengths[first + i - 1]) * 0.8, i == 2, true)
	_ball.radius = thick
	for i in range(1, count):
		_last[first + i] = from[i]
		if i >= FIXED:
			_keep_out(first + i, from[i], thick)


func _hold(a: int, b: int, length: float, pinned: bool, at_least: bool) -> void:
	var way := spots[b] - spots[a]
	var far := way.length()
	if far < 0.0001 or (at_least and far >= length):
		return
	var pull := way * (far - length) / far * (0.3 if at_least else 1.0)
	if pinned:
		spots[b] -= pull
	else:
		spots[a] += pull * 0.5
		spots[b] -= pull * 0.5


func _keep_out(i: int, from: Vector3, thick: float) -> void:
	var start := _place * from
	var goal := _place * spots[i]
	_query.transform = Transform3D(Basis.IDENTITY, start)
	_query.motion = goal - start
	_query.margin = 0.0
	var free := _space.cast_motion(_query)
	var at := start + (goal - start) * free[0]
	if free[0] < 1.0:
		_query.motion = Vector3.ZERO
		_query.margin = 0.03
		_query.transform = Transform3D(Basis.IDENTITY, at)
		var touch := _space.get_rest_info(_query)
		if not touch.is_empty():
			var normal: Vector3 = touch["normal"]
			var rest := goal - at
			var slide := rest - normal * minf(rest.dot(normal), 0.0)
			_query.margin = 0.0
			_query.motion = slide
			at += slide * _space.cast_motion(_query)[0]
			at += normal * maxf(thick - (at - (touch["point"] as Vector3)).dot(normal), 0.0) * 0.5
			var speed := at - start
			_last[i] = _place.affine_inverse() * (at - (speed - normal * speed.dot(normal)) * (1.0 - GRIP))
		else:
			_last[i] = _place.affine_inverse() * at
	spots[i] = _place.affine_inverse() * at
