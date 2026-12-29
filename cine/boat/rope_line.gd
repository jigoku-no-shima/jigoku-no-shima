extends MeshInstance3D

const SHADER := preload("res://cine/boat/rope.gdshader")
const FIBRE := preload("res://assets/paint/painted_fibre.png")

var rings := 0
var _material: ShaderMaterial


func build(count: int, radius: float, laid := false, whipped := 0.0) -> void:
	rings = count
	var section := PackedVector2Array()
	if laid:
		for strand in 3:
			for part: Vector2 in [Vector2(-29.0, 1.0), Vector2(29.0, 1.0), Vector2(60.0, 0.7)]:
				section.append(Vector2.from_angle(deg_to_rad(strand * 120.0 + part.x)) * part.y)
	else:
		for k in 5:
			section.append(Vector2.from_angle(TAU * k / 5.0))
	var sides := section.size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	for i in count:
		var shrink := 0.82 if laid and i > count - 3 else 1.0
		for k in sides:
			var at := section[k].rotated(-i * TAU / 11.0 if laid else 0.0) * shrink
			points.append(Vector3(at.x, at.y, i))
			normals.append(Vector3(at.x, at.y, 0.0).normalized())
	for i in count - 1:
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			order.append_array([a, a + sides, b, b, a + sides, b + sides])
	for end: int in [0, count - 1]:
		points.append(Vector3(0.0, 0.0, end))
		normals.append(Vector3.BACK)
		var middle := points.size() - 1
		for k in sides:
			var a := end * sides + k
			var b := end * sides + (k + 1) % sides
			order.append_array([middle, a, b] if end == 0 else [middle, b, a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = shape
	custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("fibre", FIBRE)
	_material.set_shader_parameter("rings", count)
	_material.set_shader_parameter("radius", radius)
	_material.set_shader_parameter("whipped", whipped)
	material_override = _material


func lay(points: PackedVector3Array) -> void:
	var sides := PackedVector3Array()
	var last := (points[1] - points[0]).normalized()
	var normal := last.cross(Vector3.UP if absf(last.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var axis := last.cross(along)
		if axis.length_squared() > 1e-10:
			normal = normal.rotated(axis.normalized(), last.angle_to(along))
		normal = (normal - along * normal.dot(along)).normalized()
		sides.append(normal)
		last = along
	_material.set_shader_parameter("path", points)
	_material.set_shader_parameter("side", sides)


func hang(from: Vector3, to: Vector3, slack: float, down: Vector3) -> void:
	var points := PackedVector3Array()
	for i in rings:
		var s := float(i) / (rings - 1)
		points.append(from.lerp(to, s) + down * slack * 4.0 * s * (1.0 - s))
	lay(points)


func stream(from: Vector3, length: float, down: Vector3, blow: Vector3, force: float, t: float, phase: float) -> void:
	var points := PackedVector3Array([from])
	var at := from
	for i in rings - 1:
		var s := float(i) / (rings - 1)
		var lean := force * 1.15 + force * 0.45 * sin(t * 9.0 - s * 5.0 + phase) * (0.3 + s)
		at += (down * cos(lean) + blow * sin(lean)).normalized() * length / (rings - 1)
		points.append(at)
	lay(points)


static func even(points: PackedVector3Array, count: int, step := 0.0) -> PackedVector3Array:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var gap := step if step > 0.0 else total / (count - 1)
	var out := PackedVector3Array([points[0]])
	var left := gap
	var i := 0
	var at := points[0]
	while out.size() < count:
		if i >= points.size() - 1:
			out.append(out[-1] + (points[-1] - points[-2]).normalized() * gap)
			continue
		var span := at.distance_to(points[i + 1])
		if span >= left:
			at = at.move_toward(points[i + 1], left)
			out.append(at)
			left = gap
		else:
			left -= span
			i += 1
			at = points[i]
	return out
