@tool
extends Node3D

const LOOK := preload("res://cine/kit/storm_sea.gdshader")
const SKY := &"cine_sky"
const FIRE := &"cine_fire"
const REACH := 64
const LEVELS := 7
const CELL := 1.0
const JITTER := 0.55
const FULL := 0xFFFFFFFF

@export_range(0.0, 1.0) var storm := 1.0
@export_range(0.0, 1.0) var rain := 0.0
@export_range(0.0, 1.0) var dawn := 0.0
@export var swell_size := 1.0
@export var heading := 0.0

var _time := 0.0
var _look: ShaderMaterial
var _rings: Array[MeshInstance3D] = []
var _run := Vector2.RIGHT


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 1000
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	var whole := PlaneMesh.new()
	whole.size = Vector2.ONE * REACH * 2.0
	whole.subdivide_width = REACH * 2 - 1
	whole.subdivide_depth = REACH * 2 - 1
	var ring := _make_ring(whole)
	var room := AABB(Vector3(-REACH, -14.0, -REACH), Vector3(REACH * 2.0, 28.0, REACH * 2.0))
	whole.custom_aabb = room
	ring.custom_aabb = room
	for index in LEVELS:
		var part := MeshInstance3D.new()
		part.mesh = whole if index == 0 else ring
		part.material_override = _look
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.top_level = true
		add_child(part)
		_rings.append(part)
	_follow()


func _process(_delta: float) -> void:
	_follow()


func seek(t: float) -> void:
	_time = t
	_follow()


func height_at(x: float, z: float, t: float) -> float:
	_aim()
	var p := Vector2(x, z)
	var home := Vector2i((p / CELL).floor())
	for y in [0, -1, 1]:
		for across in [0, -1, 1]:
			var key := home + Vector2i(across, y)
			var a := _spot(key)
			var b := _spot(key + Vector2i(1, 0))
			var c := _spot(key + Vector2i(0, 1))
			var d := _spot(key + Vector2i(1, 1))
			var hit := _over(p, a, b, c, t)
			if is_nan(hit):
				hit = _over(p, b, d, c, t)
			if not is_nan(hit):
				return hit
	return global_position.y + _sea(p, t)


func normal_at(x: float, z: float, t: float, span := 1.5) -> Vector3:
	var across := height_at(x + span, z, t) - height_at(x - span, z, t)
	var along := height_at(x, z + span, t) - height_at(x, z - span, t)
	return Vector3(-across, span * 2.0, -along).normalized()


func _make_ring(whole: PlaneMesh) -> ArrayMesh:
	var arrays := whole.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var hole := REACH / 2.0 - 1.0
	for index in range(0, order.size(), 3):
		var middle := (points[order[index]] + points[order[index + 1]] + points[order[index + 2]]) / 3.0
		if maxf(absf(middle.x), absf(middle.z)) > hole:
			kept.append_array([order[index], order[index + 1], order[index + 2]])
	var slim := []
	slim.resize(Mesh.ARRAY_MAX)
	slim[Mesh.ARRAY_VERTEX] = points
	slim[Mesh.ARRAY_INDEX] = kept
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, slim)
	return ring


func _follow() -> void:
	if _look == null:
		return
	_aim()
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else Vector3.ZERO
	for index in _rings.size():
		var size := CELL * (1 << index)
		var at := (Vector2(eye.x, eye.z) / (size * 2.0)).round() * size * 2.0
		_rings[index].global_transform = Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), Vector3(at.x, global_position.y, at.y))
	var sky := get_tree().get_first_node_in_group(SKY)
	if sky != null:
		dawn = sky.dawn
		var air: Dictionary = sky.air()
		for key: StringName in air:
			_look.set_shader_parameter(key, air[key])
	var fires := PackedVector4Array()
	var colors := PackedColorArray()
	for fire in get_tree().get_nodes_in_group(FIRE):
		if fires.size() < 4 and fire.is_visible_in_tree() and fire.strength > 0.0:
			fires.append(Vector4(fire.global_position.x, fire.global_position.y, fire.global_position.z, fire.strength))
			colors.append(fire.tone())
	fires.resize(4)
	colors.resize(4)
	_look.set_shader_parameter(&"fires", fires)
	_look.set_shader_parameter(&"fire_colors", colors)
	_look.set_shader_parameter(&"clock", _time)
	_look.set_shader_parameter(&"storm", storm)
	_look.set_shader_parameter(&"swell_size", swell_size)
	_look.set_shader_parameter(&"heading", _run)
	_look.set_shader_parameter(&"rain", rain)
	_look.set_shader_parameter(&"dawn", dawn)
	_look.set_shader_parameter(&"eye", Vector2(eye.x, eye.z))
	_look.set_shader_parameter(&"level", global_position.y)
	_look.set_shader_parameter(&"grid", CELL)
	_look.set_shader_parameter(&"reach", float(REACH))


func _aim() -> void:
	_run = Vector2.from_angle(deg_to_rad(heading))


func _over(p: Vector2, a: Vector2, b: Vector2, c: Vector2, t: float) -> float:
	var whole := (b - a).cross(c - a)
	var u := (p - a).cross(c - a) / whole
	var v := (b - a).cross(p - a) / whole
	if u < 0.0 or v < 0.0 or u + v > 1.0:
		return NAN
	return global_position.y + _sea(a, t) * (1.0 - u - v) + _sea(b, t) * u + _sea(c, t) * v


func _spot(key: Vector2i) -> Vector2:
	return Vector2(key) * CELL + (Vector2(_hash(key.x, key.y), _hash(key.x + 7919, key.y + 104729)) - Vector2(0.5, 0.5)) * JITTER * CELL


func _hash(x: int, y: int) -> float:
	var n := ((x & FULL) * 1597334677 ^ (y & FULL) * 3812015801) & FULL
	n = (n ^ (n >> 15)) * 2246822519 & FULL
	return (n >> 8) / 16777215.0


func _noise(p: Vector2) -> float:
	var x := floori(p.x)
	var y := floori(p.y)
	var f := p - p.floor()
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	return lerpf(lerpf(_hash(x, y), _hash(x + 1, y), f.x), lerpf(_hash(x, y + 1), _hash(x + 1, y + 1), f.x), f.y)


func _swell(p: Vector2, dir: Vector2, length: float, speed: float, t: float) -> float:
	return sin(p.dot(dir.normalized()) * 6.2831 / length - t * speed)


func _peak(p: Vector2, turn: Vector2, length: float, speed: float, sharp: float, t: float) -> float:
	var dir := Vector2(_run.x * turn.x - _run.y * turn.y, _run.y * turn.x + _run.x * turn.y)
	return pow(_swell(p, dir, length, speed, t) * 0.5 + 0.5, sharp)


func _sea(p: Vector2, t: float) -> float:
	var w := _swell(p, Vector2(1.0, 0.35), 26.0, 1.0, t) * 0.4
	w += _swell(p, Vector2(0.6, 1.0), 17.0, 1.35, t) * 0.27
	w += _swell(p, Vector2(-0.4, 1.0), 11.0, 1.8, t) * 0.18
	w += _swell(p, Vector2(1.0, -0.8), 7.0, 2.3, t) * 0.15
	var chop := pow(clampf(w * 0.5 + 0.5, 0.0, 1.0), 1.6)
	if storm <= 0.0:
		return chop * 0.9
	var q := p + (Vector2(_noise(p * 0.021), _noise(p * 0.021 + Vector2(37.0, 11.0))) - Vector2(0.5, 0.5)) * 17.0
	var gust := lerpf(0.5, 1.2, _noise(p * 0.013 - Vector2(0.05, 0.03) * t))
	var big := _peak(q, Vector2(1.0, 0.0), 61.0, 0.95, 1.8, t) * 2.9
	big += _peak(q, Vector2(1.0, 0.55), 41.0, 1.17, 1.7, t) * 1.7
	big += _peak(q, Vector2(1.0, -0.7), 27.0, 1.5, 1.7, t)
	return chop * 0.9 * (1.0 + 0.2 * storm) + storm * swell_size * (big * gust - 1.9)
