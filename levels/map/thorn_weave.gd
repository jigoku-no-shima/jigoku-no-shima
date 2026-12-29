extends RefCounted

const VINES := ["thorn_cane", "thorn_branch"]
const SPIKES := "thorn_wood"
const BURIED := 0.8
const SPREAD := 0.55
const ROOM := 12.0

var middle := Vector3.ZERO
var along := Vector3.RIGHT
var half := 1.0

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _roots := PackedFloat32Array()
var _timing := PackedVector2Array()
var _sides := PackedVector2Array()
var _index := PackedInt32Array()
var _vines := PackedInt32Array()

func add(clump: Node3D) -> void:
	_vines.clear()
	for model: MeshInstance3D in clump.find_children("*", "MeshInstance3D", true, false):
		for spikes: bool in [false, true]:
			for surface in model.mesh.get_surface_count():
				if (_part(model, surface) == SPIKES) == spikes:
					_add_surface(model, surface, clump.global_position.y - BURIED)
		model.hide()

func build(look: Material) -> MeshInstance3D:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _points
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_COLOR] = _colors
	data[Mesh.ARRAY_CUSTOM0] = _roots
	data[Mesh.ARRAY_TEX_UV] = _timing
	data[Mesh.ARRAY_TEX_UV2] = _sides
	data[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	if not _points.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(0, look)
		mesh.custom_aabb = mesh.get_aabb().grow(ROOM)
	var woven := MeshInstance3D.new()
	woven.mesh = mesh
	woven.top_level = true
	return woven

func _part(model: MeshInstance3D, surface: int) -> String:
	return model.mesh.surface_get_material(surface).resource_name

func _add_surface(model: MeshInstance3D, surface: int, ground: float) -> void:
	var arrays := model.mesh.surface_get_arrays(surface)
	var part := _part(model, surface)
	var linear := (model.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_color.srgb_to_linear()
	var tint := Color(sqrt(linear.r), sqrt(linear.g), sqrt(linear.b), 1.0 if part in VINES or part == SPIKES else 0.0)
	var first := _points.size()
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_points.append_array(model.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var shades: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	for i in normals.size():
		_normals.append((model.global_basis * normals[i]).normalized())
		var shade := shades[i] if i < shades.size() else Color.WHITE
		_colors.append(Color(tint.r * sqrt(shade.r), tint.g * sqrt(shade.g), tint.b * sqrt(shade.b), tint.a))
	_roots.resize(_points.size() * 4)
	_timing.resize(_points.size())
	_sides.resize(_points.size())
	for corner in corners:
		_index.append(first + corner)
	if tint.a == 0.0:
		_root_core(first)
		return
	for strand: PackedInt32Array in _strands(first, corners):
		if part == SPIKES:
			_root_spike(strand)
		else:
			_root_vine(strand, ground)

func _strands(first: int, corners: PackedInt32Array) -> Array:
	var seen := {}
	var owner := PackedInt32Array()
	for i in range(first, _points.size()):
		var key := Vector3i((_points[i] * 1000.0).round())
		owner.append(seen.get_or_add(key, i - first))
	for i in range(0, corners.size(), 3):
		var top := _owner(owner, corners[i])
		owner[_owner(owner, corners[i + 1])] = top
		owner[_owner(owner, corners[i + 2])] = top
	var strands := {}
	for i in owner.size():
		var top := _owner(owner, i)
		if not strands.has(top):
			strands[top] = PackedInt32Array()
		strands[top].append(first + i)
	return strands.values()

func _owner(owner: PackedInt32Array, at: int) -> int:
	while owner[at] != at:
		at = owner[at]
	return at

func _offset(point: Vector3) -> float:
	return (point - middle).dot(along)

func _root_core(first: int) -> void:
	for i in range(first, _points.size()):
		var offset := _offset(_points[i])
		var root := _points[i] + along * clampf(offset, -1.0, 1.0)
		root.y = middle.y - BURIED
		var far := minf(absf(offset) / half, 1.0)
		_set_root(i, root, Vector2(far * SPREAD, 1.0 - far), Vector2(0.0, 1.0))

func _root_vine(strand: PackedInt32Array, ground: float) -> void:
	var center := 0.0
	for i in strand:
		center += _offset(_points[i]) / strand.size()
	var outward := signf(center)
	var root := _points[strand[0]]
	for i in strand:
		if _offset(_points[i]) * outward - _points[i].y > _offset(root) * outward - root.y:
			root = _points[i]
	root.y = ground
	var reach := 0.0
	for i in strand:
		reach = maxf(reach, _points[i].distance_to(root))
	var delay := clampf(absf(center) / half + randf() * 0.3 - 0.1, 0.0, 1.0) * SPREAD
	var side := Vector2(randf(), -outward)
	for i in strand:
		_set_root(i, root, Vector2(delay, _points[i].distance_to(root) / reach), side)
	_vines.append_array(strand)

func _root_spike(strand: PackedInt32Array) -> void:
	var near := _vines[0]
	for i in _vines:
		if _points[i].distance_squared_to(_points[strand[0]]) < _points[near].distance_squared_to(_points[strand[0]]):
			near = i
	var root := Vector3(_roots[near * 4], _roots[near * 4 + 1], _roots[near * 4 + 2])
	for i in strand:
		_set_root(i, root, _timing[near], _sides[near])

func _set_root(i: int, root: Vector3, timing: Vector2, side: Vector2) -> void:
	_roots[i * 4] = root.x
	_roots[i * 4 + 1] = root.y
	_roots[i * 4 + 2] = root.z
	_timing[i] = timing
	_sides[i] = side
