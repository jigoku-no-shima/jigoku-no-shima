extends RefCounted

const PIECES := 18
const TICK := 1.0 / 120.0
const GRAVITY := 14.0
const DRAG := 0.985
const TIGHTEN := 7
const THICK := 0.05
const CAGE := 0.62
const ROOF_TOP := 0.68
const ROOF_SLOPE := 0.72
const ON_ROOF := 0.25
const HERO_WIDE := 0.42
const HERO_HIGH := 1.15

var points := PackedVector3Array()
var length := 1.0
var hero := Vector3.INF

var _old := PackedVector3Array()
var _left := 0.0

func lay(from: Vector3, to: Vector3) -> void:
	points.clear()
	for i in PIECES + 1:
		points.append(from.lerp(to, float(i) / PIECES))
	_old = points.duplicate()
	length = from.distance_to(to)

func carry(by: Transform3D) -> void:
	for i in points.size():
		points[i] = by * points[i]
	_old = points.duplicate()

## Bends a straight hanging chain into loose loops, so it falls in a heap and never balances upright
func coil(wide: float) -> void:
	for i in range(1, points.size()):
		points[i] += Vector3(sin(i * 1.1), 0.0, cos(i * 1.1) - 1.0) * wide * (0.7 + 0.3 * sin(i * 0.7))
	_old = points.duplicate()

func step(delta: float, pin: Vector3, ground: float, keep_off: Vector3, room: float, cage: Vector3) -> void:
	_left = minf(_left + delta, 0.05)
	while _left >= TICK:
		_left -= TICK
		_tick(pin, ground, keep_off, room, cage)
	points[0] = pin

func _tick(pin: Vector3, ground: float, keep_off: Vector3, room: float, cage: Vector3) -> void:
	for i in range(1, points.size()):
		var now := points[i]
		var slow := 0.8 if now.y <= ground + THICK + 0.01 else DRAG
		points[i] = now + (now - _old[i]) * slow + Vector3.DOWN * GRAVITY * TICK * TICK
		_old[i] = now
	points[0] = pin
	var piece := length / PIECES
	for turn in TIGHTEN:
		for i in PIECES:
			var way := points[i + 1] - points[i]
			var far := way.length()
			if far < 0.0001:
				continue
			var fix := way * (far - piece) / far
			if i == 0:
				points[1] -= fix
			else:
				points[i] += fix * 0.5
				points[i + 1] -= fix * 0.5
	for i in range(1, points.size()):
		var at := points[i]
		at = _off_body(at, keep_off, room, 1.9)
		if hero != Vector3.INF:
			at = _off_body(at, hero, HERO_WIDE, HERO_HIGH)
		if cage != Vector3.INF:
			at = _off_cage(at, cage)
		at.y = maxf(at.y, ground + THICK)
		points[i] = at

func _off_body(at: Vector3, body: Vector3, room: float, high: float) -> Vector3:
	var off := Vector2(at.x - body.x, at.z - body.z)
	if off.length() >= room or off.length() <= 0.01 or at.y >= body.y + high:
		return at
	off = off.normalized() * room
	return Vector3(body.x + off.x, at.y, body.z + off.y)

func _off_cage(at: Vector3, cage: Vector3) -> Vector3:
	var off := Vector2(at.x - cage.x, at.z - cage.z)
	var under := cage.y + ROOF_TOP - ROOF_SLOPE * off.length() - at.y
	if off.length() >= CAGE or under <= 0.0:
		return at
	if under < ON_ROOF:
		return at + Vector3.UP * under
	off = (off if off.length() > 0.01 else Vector2.RIGHT * 0.01).normalized() * CAGE
	return Vector3(cage.x + off.x, at.y, cage.z + off.y)
