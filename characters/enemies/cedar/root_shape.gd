extends RefCounted

const SIDES := 7
const RINGS := 9
const KINDS := 5

const THORNS := 7

static var _made: Dictionary[int, ArrayMesh] = {}
static var _thorny: Dictionary[int, ArrayMesh] = {}

static func pick() -> ArrayMesh:
	return kind(randi() % KINDS)

static func kind(index: int) -> ArrayMesh:
	if not _made.has(index):
		_made[index] = _build(index)
	return _made[index]

static func thorny(index: int) -> ArrayMesh:
	if not _thorny.has(index):
		_thorny[index] = _build(index, true)
	return _thorny[index]

static func _build(index: int, with_thorns := false) -> ArrayMesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = 71 + index * 13
	var hook := chance.randf_range(0.18, 0.34)
	var twist := chance.randf_range(-1.0, 1.0)
	var phase := chance.randf() * TAU
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		var up := float(ring) / RINGS
		var middle := _middle(up, hook, twist, phase)
		var thick := _thick(up, phase)
		for side in SIDES + 1:
			var angle := TAU * side / SIDES
			var ridge := 1.0 + 0.18 * cos(angle * 3.0 + up * 5.0 + phase)
			tool.set_uv(Vector2(float(side) / SIDES, up * 2.0))
			tool.add_vertex(middle + Vector3(sin(angle), 0.0, cos(angle)) * thick * ridge * 0.28)
	for ring in RINGS:
		for side in SIDES:
			var at := ring * (SIDES + 1) + side
			for corner: int in [at, at + SIDES + 1, at + 1, at + 1, at + SIDES + 1, at + SIDES + 2]:
				tool.add_index(corner)
	if with_thorns:
		for i in THORNS:
			var up := 0.2 + 0.68 * i / THORNS
			_add_thorn(tool, _middle(up, hook, twist, phase), i * 2.4 + phase, _thick(up, phase) * 0.28)
		for i in THORNS * 12:
			tool.add_index((RINGS + 1) * (SIDES + 1) + i)
	tool.generate_normals()
	return tool.commit()

static func _middle(up: float, hook: float, twist: float, phase: float) -> Vector3:
	return Vector3(sin(up * 5.0 + phase) * 0.05 * up + twist * 0.1 * up * up, up - 0.5, -hook * up * up + cos(up * 6.0 + phase) * 0.03 * up)

static func _thick(up: float, phase: float) -> float:
	return pow(1.0 - up, 0.75) * (1.0 + 0.16 * sin(up * 17.0 + phase)) * 0.5 + 0.004

static func _add_thorn(tool: SurfaceTool, at: Vector3, angle: float, thick: float) -> void:
	var out := Vector3(sin(angle), 0.0, cos(angle))
	var side := out.cross(Vector3.UP)
	var root := at + out * thick * 0.6
	var tip := at + out * (thick + 0.13) + Vector3.UP * 0.1
	var ring: Array[Vector3] = [root + side * 0.032, root + Vector3.UP * 0.05, root - side * 0.032, root - Vector3.UP * 0.05]
	for i in 4:
		for corner: Vector3 in [ring[i], ring[(i + 1) % 4], tip]:
			tool.set_uv(Vector2(0.1 * i, corner.y))
			tool.add_vertex(corner)
