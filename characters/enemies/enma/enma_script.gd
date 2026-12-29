extends RefCounted

const SIGNS: Array[Array] = [
	[[0.06, 0.20, 0.06, 0.16, 0.15, 0.15, 0.50, 0.17, 0.07, 0.82, 0.11, 0.11, 0.95, 0.17, 0.15, 0.86, 0.30, 0.02], [0.30, 0.02, 0.10, 0.27, 0.30, 0.12, 0.18, 0.66, 0.08, 0.02, 0.92, 0.01], [0.66, 0.00, 0.08, 0.69, 0.30, 0.12, 0.72, 0.68, 0.10, 0.84, 0.94, 0.15, 0.99, 0.84, 0.01], [0.40, 0.44, 0.04, 0.50, 0.52, 0.15, 0.46, 0.66, 0.02]],
	[[0.56, 0.00, 0.04, 0.44, 0.20, 0.13, 0.28, 0.42, 0.10, 0.46, 0.60, 0.12, 0.62, 0.78, 0.09, 0.34, 0.99, 0.01], [0.78, 0.22, 0.13, 0.70, 0.40, 0.07, 0.58, 0.48, 0.01], [0.08, 0.50, 0.03, 0.12, 0.66, 0.14, 0.22, 0.78, 0.02], [0.84, 0.58, 0.02, 0.94, 0.74, 0.13, 0.80, 0.94, 0.02]],
	[[0.02, 0.40, 0.02, 0.24, 0.16, 0.12, 0.58, 0.10, 0.08, 0.98, 0.36, 0.14, 0.90, 0.46, 0.02], [0.10, 0.56, 0.10, 0.36, 0.76, 0.06, 0.68, 0.74, 0.11, 0.92, 0.58, 0.01], [0.50, 0.32, 0.05, 0.56, 0.44, 0.17, 0.48, 0.58, 0.03], [0.50, 0.84, 0.12, 0.40, 0.95, 0.04, 0.16, 1.00, 0.01]],
	[[0.62, 0.00, 0.12, 0.46, 0.26, 0.08, 0.54, 0.56, 0.12, 0.40, 0.84, 0.12, 0.14, 0.86, 0.07, 0.16, 0.66, 0.05, 0.34, 0.68, 0.01], [0.10, 0.18, 0.13, 0.24, 0.32, 0.07, 0.38, 0.30, 0.01], [0.74, 0.22, 0.03, 0.90, 0.32, 0.13, 0.96, 0.48, 0.02], [0.72, 0.62, 0.12, 0.78, 0.80, 0.09, 0.98, 0.94, 0.01]],
	[[0.50, 0.00, 0.05, 0.54, 0.09, 0.15, 0.48, 0.17, 0.03], [0.04, 0.34, 0.04, 0.22, 0.22, 0.13, 0.56, 0.24, 0.06, 0.96, 0.30, 0.15, 0.93, 0.40, 0.02], [0.52, 0.26, 0.08, 0.50, 0.62, 0.12, 0.42, 0.96, 0.02], [0.18, 0.44, 0.03, 0.06, 0.66, 0.13, 0.24, 0.80, 0.09, 0.34, 0.66, 0.01], [0.80, 0.46, 0.03, 0.70, 0.68, 0.12, 0.84, 0.84, 0.10, 0.98, 0.70, 0.01]],
	[[0.16, 0.04, 0.13, 0.36, 0.14, 0.06, 0.60, 0.04, 0.12, 0.84, 0.14, 0.02], [0.08, 0.34, 0.12, 0.34, 0.44, 0.06, 0.62, 0.32, 0.13, 0.92, 0.46, 0.02], [0.02, 0.66, 0.05, 0.28, 0.72, 0.14, 0.64, 0.62, 0.07, 0.94, 0.72, 0.16, 0.78, 0.96, 0.07, 0.44, 0.98, 0.01]],
	[[0.34, 0.00, 0.12, 0.22, 0.28, 0.08, 0.02, 0.50, 0.01], [0.62, 0.02, 0.13, 0.46, 0.36, 0.09, 0.14, 0.76, 0.01], [0.90, 0.10, 0.14, 0.76, 0.46, 0.10, 0.44, 0.80, 0.12, 0.60, 0.98, 0.10, 0.94, 0.90, 0.01], [0.86, 0.60, 0.03, 0.92, 0.70, 0.12, 0.86, 0.78, 0.02]],
	[[0.62, 0.02, 0.06, 0.24, 0.12, 0.13, 0.30, 0.36, 0.08, 0.72, 0.52, 0.11, 0.66, 0.82, 0.13, 0.30, 0.80, 0.07, 0.34, 0.54, 0.09, 0.80, 0.22, 0.01], [0.90, 0.02, 0.12, 0.96, 0.14, 0.03], [0.06, 0.60, 0.13, 0.04, 0.80, 0.09, 0.16, 0.99, 0.01]],
	[[0.02, 0.22, 0.03, 0.22, 0.10, 0.14, 0.56, 0.16, 0.07, 0.94, 0.06, 0.15, 0.98, 0.20, 0.02], [0.22, 0.24, 0.12, 0.24, 0.50, 0.09, 0.10, 0.78, 0.01], [0.54, 0.24, 0.13, 0.60, 0.60, 0.11, 0.46, 0.86, 0.09, 0.26, 0.96, 0.01], [0.84, 0.26, 0.12, 0.90, 0.52, 0.09, 0.80, 0.80, 0.01], [0.74, 0.88, 0.04, 0.84, 0.94, 0.14, 0.76, 1.02, 0.02]],
]
const LINES: Array[Array] = [[0, 5, 3], [6, 2, 1], [4, 8, 7], [3, 0, 2], [1, 6, 5], [8, 4, 0], [2, 7, 3], [5, 1, 4]]
const NAME: Array[int] = [7, 2, 1]
const STRUCK := {1: 1, 4: 1, 6: 1}
const COLUMNS := 9
const NAMED := 8
const PITCH := 0.29
const TOP := 1.93
const MARGIN := 0.055
const DEEP := 0.765
const SIZE := 0.195
const ROW := 0.23
const SEATS: Array[Vector2] = [Vector2(1.6, 3.5), Vector2(3.95, 5.85), Vector2(6.3, 8.2)]
const NAME_SEATS: Array[Vector2] = [Vector2(0.6, 1.42), Vector2(1.6, 2.42), Vector2(2.6, 3.3)]
const STRIKE := Vector2(10.05, 10.45)
const SECONDS := 15.0
const NAME_SECONDS := 7.2
const LIFTED := 0.07
const BOLD := 1.3
const PAUSES := 0.36
const LEAVES := 0.55
const NAME_LEAVES := 0.28
const FINE := 4
const PIXELS := 96
const EDGE := 3.5

static var _lines: Array[Array] = []
static var _ink: Texture2D
static var _order: Texture2D


static func strokes(column: int) -> Array:
	if _lines.is_empty():
		for i in COLUMNS:
			_lines.append(_plan(i))
	return _lines[column]


static func _plan(column: int) -> Array:
	var made := []
	var signs: Array = NAME if column == NAMED else LINES[column]
	var seats := NAME_SEATS if column == NAMED else SEATS
	for row in signs.size():
		var parts: Array = SIGNS[signs[row]]
		var lines := parts.map(func(flat: Array) -> PackedVector3Array: return _curve(flat, row))
		var weights := lines.map(func(line: PackedVector3Array) -> float: return _length(line) + 0.05)
		var all: float = weights.reduce(func(sum: float, one: float) -> float: return sum + one)
		var gap := PAUSES * (seats[row].y - seats[row].x) / parts.size()
		var writes := seats[row].y - seats[row].x - gap * (parts.size() - 1)
		var at := seats[row].x
		for i in parts.size():
			var share: float = writes * weights[i] / all
			made.append({"from": at, "to": at + share, "line": lines[i]})
			at += share + gap
	if STRUCK.has(column):
		var flat: Array = [-0.12, 0.30, 0.05, 0.08, 0.40, 0.20, 0.50, 0.50, 0.12, 0.84, 0.62, 0.15, 1.0, 0.60, 0.01]
		made.append({"from": STRIKE.x, "to": STRIKE.y, "line": _curve(flat, STRUCK[column])})
	return made


static func _curve(flat: Array, row: int) -> PackedVector3Array:
	var keys := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		keys.append(Vector3((0.5 - flat[i]) * SIZE, TOP - row * ROW - flat[i + 1] * SIZE, flat[i + 2] * SIZE * BOLD))
	var line := PackedVector3Array()
	for i in keys.size() - 1:
		var before := keys[maxi(i - 1, 0)]
		var after := keys[mini(i + 2, keys.size() - 1)]
		for k in 10:
			line.append(keys[i].cubic_interpolate(keys[i + 1], before, after, k / 10.0))
	line.append(keys[-1])
	return line


static func _length(line: PackedVector3Array) -> float:
	var sum := 0.0
	for i in line.size() - 1:
		sum += Vector2(line[i].x, line[i].y).distance_to(Vector2(line[i + 1].x, line[i + 1].y))
	return sum


static func brush_at(column: int, seconds: float) -> Dictionary:
	var slow := NAME_LEAVES if column == NAMED else LEAVES
	var before := {}
	for stroke: Dictionary in strokes(column):
		var line: PackedVector3Array = stroke["line"]
		if seconds < stroke["from"]:
			if before.is_empty():
				return _held(line[0], stroke["from"] - seconds, slow)
			var span: float = stroke["from"] - before["to"]
			if span > 0.6:
				return _held(line[0], stroke["from"] - seconds, slow) if stroke["from"] - seconds < span / 2.0 else _held(before["line"][-1], seconds - before["to"], slow)
			var share: float = (seconds - before["to"]) / span
			var from: Vector3 = (before["line"] as PackedVector3Array)[-1]
			var at := from.lerp(line[0], smoothstep(0.0, 1.0, share))
			return {"at": Vector3(at.x, sin(share * PI) * minf(LIFTED, span * 0.35), at.y), "weight": 1.0, "wide": 0.0}
		if seconds <= stroke["to"]:
			var place: float = (seconds - stroke["from"]) / (stroke["to"] - stroke["from"]) * (line.size() - 1)
			var here := line[int(place)].lerp(line[mini(int(place) + 1, line.size() - 1)], fposmod(place, 1.0))
			return {"at": Vector3(here.x, 0.0, here.y), "weight": 1.0, "wide": here.z}
		before = stroke
	return _held((before["line"] as PackedVector3Array)[-1], seconds - before["to"], slow)


static func _held(at: Vector3, away: float, slow: float) -> Dictionary:
	var left := smoothstep(0.0, slow, away)
	return {"at": Vector3(at.x, left * 0.09, at.y), "weight": 1.0 - left, "wide": 0.0}


static func ink() -> Texture2D:
	if _ink == null:
		_paint()
	return _ink


static func order() -> Texture2D:
	if _order == null:
		_paint()
	return _order


static func _paint() -> void:
	var high := roundi(PIXELS * DEEP / PITCH)
	var ink_image := Image.create(PIXELS * COLUMNS * 2, high * 2, false, Image.FORMAT_L8)
	var order_image := Image.create(PIXELS * COLUMNS, high, false, Image.FORMAT_RH)
	for column in COLUMNS:
		var plan := strokes(column).duplicate()
		var whole := NAME_SECONDS if column == NAMED else SECONDS
		plan.reverse()
		for stroke: Dictionary in plan:
			var line: PackedVector3Array = stroke["line"]
			for i in range(line.size() - 2, -1, -1):
				var a := line[i]
				var b := line[i + 1]
				for k in range(FINE - 1, -1, -1):
					var share := k / float(FINE)
					var at := a.lerp(b, share)
					var middle := Vector2((column + 0.5 - at.x / PITCH) * PIXELS, (TOP - at.y + MARGIN) / PITCH * PIXELS)
					var radius := at.z / PITCH * PIXELS / 2.0
					var when: float = lerpf(stroke["from"], stroke["to"], (i + share) / (line.size() - 1)) / whole
					_dot(ink_image, middle * 2.0, radius * 2.0, Color.WHITE)
					_dot(order_image, middle, radius + EDGE, Color(when, 0.0, 0.0))
	ink_image.resize(PIXELS * COLUMNS, high, Image.INTERPOLATE_LANCZOS)
	ink_image.generate_mipmaps()
	_ink = ImageTexture.create_from_image(ink_image)
	_order = ImageTexture.create_from_image(order_image)


static func _dot(image: Image, middle: Vector2, radius: float, color: Color) -> void:
	for y in range(roundi(middle.y - radius), roundi(middle.y + radius) + 1):
		var half := sqrt(maxf(radius * radius - (y - middle.y) * (y - middle.y), 0.0))
		image.fill_rect(Rect2i(roundi(middle.x - half), y, maxi(roundi(half * 2.0), 1), 1), color)
