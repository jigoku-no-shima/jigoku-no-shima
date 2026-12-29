extends Node3D

const LOOK := preload("res://characters/enemies/enma/enma_needles.gdshader")
const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const KINDS := 3
const SIDES := 7
const RINGS := 9
const RISE := 0.11
const STAND := 0.42
const SINK := 0.4
const FOOT := 0.13

static var _shapes: Array[ArrayMesh] = []

var _needles: MultiMeshInstance3D
var _rest: Array[Transform3D] = []
var _late: Array[float] = []
var _age := 0.0
var _look := ShaderMaterial.new()


static func shape(kind: int) -> ArrayMesh:
	if _shapes.is_empty():
		for i in KINDS:
			_shapes.append(_forge(i))
	return _shapes[kind]


static func grow(parent: Node, spots: Array[Vector3], away_from: Vector3) -> Node3D:
	var row: Node3D = new()
	parent.add_child(row)
	row.global_position = spots[0]
	row._stand(spots, away_from)
	return row


func _stand(spots: Array[Vector3], away_from: Vector3) -> void:
	_look.shader = LOOK
	_needles = MultiMeshInstance3D.new()
	_needles.multimesh = MultiMesh.new()
	_needles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_needles.multimesh.mesh = shape(randi() % KINDS)
	_needles.material_override = _look
	_needles.layers = EnmaBoss.BODY_LAYER
	for spot in spots:
		var out := ((spot - away_from) * Vector3(1.0, 0.0, 1.0)).normalized()
		var tall := randf_range(1.15, 1.75)
		for k in 3:
			var size := tall * [1.0, 0.62, 0.45][k] as float
			var lean := Basis(out.cross(Vector3.UP).normalized(), -randf_range(0.12, 0.4)) * Basis(Vector3.UP, randf() * TAU)
			var beside := out.rotated(Vector3.UP, TAU * k / 3.0 + randf_range(-0.5, 0.5)) * (0.0 if k == 0 else randf_range(0.28, 0.45))
			_rest.append(Transform3D(lean.scaled(Vector3(size * 0.85, size, size * 0.85)), spot + beside - global_position))
			_late.append(randf() * 0.05)
	_needles.multimesh.instance_count = _rest.size()
	add_child(_needles)
	_needles.custom_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	for i in range(0, spots.size(), 3):
		GroundBurst.spawn(get_parent(), spots[i], 0.7, 0.0, 0.7).to_stone(EnmaBoss.ASH, EnmaBoss.ROCK)
		Sparks.burst(get_parent(), spots[i] + Vector3.UP * 0.2, 9, Vector2(2.5, 6.5), 0.5)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= RISE + 0.1 + STAND + SINK:
		queue_free()
		return
	for i in _rest.size():
		var up := clampf((_age - _late[i]) / RISE, 0.0, 1.0)
		up = 1.0 + 2.7 * pow(up - 1.0, 3.0) + 1.7 * pow(up - 1.0, 2.0)
		var down := smoothstep(0.0, 1.0, (_age - RISE - STAND - _late[i] * 2.0) / SINK)
		var at := _rest[i]
		at.origin -= at.basis.y * (1.06 * (1.0 - up + down * down) + FOOT)
		_needles.multimesh.set_instance_transform(i, at)
	_look.set_shader_parameter(&"heat", 1.0 - smoothstep(0.25, RISE + STAND + SINK * 0.6, _age))


static func _forge(kind: int) -> ArrayMesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = 41 + kind * 17
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var bend := Vector2(chance.randf_range(-0.16, 0.16), chance.randf_range(-0.16, 0.16))
	_spike(tool, Vector3.ZERO, Vector3.UP, 1.0, 0.17, bend, chance)
	for i in 2 + kind % 2:
		var high := 0.22 + 0.2 * i + chance.randf_range(-0.04, 0.04)
		var turn := chance.randf() * TAU
		var out := Vector3(sin(turn), 0.0, cos(turn))
		_spike(tool, Vector3(bend.x, 0.0, bend.y) * high * high + Vector3.UP * high, (out + Vector3.UP * 0.75).normalized(), 0.3 - 0.05 * i, 0.065, Vector2.ZERO, chance)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _spike(tool: SurfaceTool, from: Vector3, up: Vector3, length: float, wide: float, bend: Vector2, chance: RandomNumberGenerator) -> void:
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var front := side.cross(up)
	var rings: Array[PackedVector3Array] = []
	for i in RINGS + 1:
		var k := float(i) / RINGS
		var middle := from + up * length * k + Vector3(bend.x, 0.0, bend.y) * k * k
		var ring := PackedVector3Array()
		for j in SIDES:
			var ridge := 1.0 if j % 2 == 0 else 0.78
			var angle := TAU * j / SIDES + k * 0.9
			ring.append(middle + (side * sin(angle) + front * cos(angle)) * wide * ridge * pow(1.0 - k, 0.8) * (1.0 + chance.randf_range(-0.05, 0.05)))
		rings.append(ring)
	for i in RINGS:
		for j in SIDES:
			var next := (j + 1) % SIDES
			for corner: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, next), Vector2i(i, j), Vector2i(i + 1, next), Vector2i(i, next)]:
				var light := 1.0 if corner.y % 2 == 0 else 0.35
				tool.set_color(Color(light, light, light))
				tool.set_uv(Vector2(0.0, rings[corner.x][corner.y].y))
				tool.add_vertex(rings[corner.x][corner.y])
