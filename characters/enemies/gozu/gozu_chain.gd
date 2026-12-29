@tool
extends MultiMeshInstance3D

const LINK := preload("res://assets/cave/gozu_link.glb")
const STEP := 0.125
const MOST := 90
const BENDS := 24

@export var hang: float = 0.0: set = _set_hang
@export var thick: float = 1.0

func _ready() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = link_mesh()
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	_set_hang(hang)

static func link_mesh() -> Mesh:
	var model := LINK.instantiate()
	var mesh := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	model.free()
	return mesh

func _set_hang(length: float) -> void:
	hang = length
	if multimesh != null and hang > 0.0:
		_lay(Vector3.ZERO, Vector3.UP * hang, 0.0)

func span(from: Vector3, to: Vector3, sag: float) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_lay(from, to, sag)

func along(points: PackedVector3Array) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_string(points)

func _lay(from: Vector3, to: Vector3, sag: float) -> void:
	var points := PackedVector3Array()
	for i in BENDS + 1:
		var k := float(i) / BENDS
		points.append(from.lerp(to, k) + Vector3.DOWN * sag * 4.0 * k * (1.0 - k))
	_string(points)

func _string(points: PackedVector3Array) -> void:
	var box := AABB(points[0], Vector3.ZERO)
	var count := 0
	var step := STEP * thick
	var left := step * 0.5
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var length := way.length()
		box = box.expand(points[i + 1])
		while left < length and count < MOST:
			var up := way / length
			var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
			var turned := Basis(side, up, side.cross(up)) * Basis(Vector3.UP, PI / 2.0 * (count % 2)) * thick
			multimesh.set_instance_transform(count, Transform3D(turned, points[i] + up * left))
			count += 1
			left += step
		left -= length
	multimesh.visible_instance_count = count
	custom_aabb = box.grow(0.3)
