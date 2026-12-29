## The ground Gozu set alight: where it runs, how high it lies, when each spot caught fire, and the burn mark left on it
extends MeshInstance3D

const LOOK := preload("res://characters/enemies/gozu/fire/gozu_lane.gdshader")
const ROW := 0.25
const PITCH := 0.2
const SPOTS := 64
const SIDES: Array[float] = [-0.95, -0.5, 0.0, 0.5, 0.95]
const LIFT := 0.03
const REACH := 1.3
const STEEPEST := 0.32
const LASTS := 10.0

var centers: Array[Vector3] = []
var tilts: Array[float] = []
var front := 0.0
var age := 0.0

var _lit: Array[float] = []
var _out_at := INF
var _way := Vector3.FORWARD
var _points := PackedVector3Array()
var _spots := PackedVector2Array()
var _skip: Array[RID] = []

static func start(parent: Node, from: Vector3, way: Vector3, skip: Array[RID]) -> MeshInstance3D:
	var lane: MeshInstance3D = new()
	lane._skip = skip
	lane._way = (way * Vector3(1, 0, 1)).normalized()
	parent.add_child(lane)
	lane._add_row(from)
	return lane

func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = ArrayMesh.new()
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.render_priority = -1
	material_override = look

## Lays the way on to point, ahead of the fire
func lead(point: Vector3) -> void:
	var gone := false
	while true:
		var gap := (point - centers[-1]) * Vector3(1, 0, 1)
		if gap.length() < ROW:
			break
		_way = _way.slerp(gap.normalized(), 0.6).normalized() if _way.dot(gap) > 0.0 else gap.normalized()
		_add_row(centers[-1] + gap.normalized() * ROW)
		gone = true
	if gone:
		_lay()

func burn_to(length: float) -> void:
	front = maxf(front, minf(length, (centers.size() - 1) * ROW))
	while _lit.size() < SPOTS and (_lit.size() + 0.5) * PITCH <= front:
		_lit.append(age)

func go_out() -> void:
	_out_at = minf(_out_at, age)

func ages(stay: float) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(SPOTS)
	for i in SPOTS:
		var since := age - _lit[i] if i < _lit.size() else 0.0
		all[i] = maxf(since, stay + age - _out_at) if _out_at < INF else since
	return all

func youngest() -> float:
	return age - _lit[-1] if not _lit.is_empty() else age

func _process(delta: float) -> void:
	age += delta
	var look := material_override as ShaderMaterial
	look.set_shader_parameter(&"front", front)
	look.set_shader_parameter(&"ages", ages(0.0))
	if youngest() > LASTS:
		queue_free()

func _add_row(center: Vector3) -> void:
	var side := _way.cross(Vector3.UP)
	var level := center.y
	var middle := _ground(center, level)
	var heights: Array[float] = []
	for off in SIDES:
		var point := center + side * off
		point.y = _ground(point, middle)
		heights.append(point.y)
		_points.append(point + Vector3.UP * LIFT)
		_spots.append(Vector2(off, centers.size() * ROW))
	centers.append(Vector3(center.x, (heights[1] + heights[2] + heights[3]) / 3.0, center.z))
	tilts.append((heights[3] - heights[1]) / (SIDES[3] - SIDES[1]))

func _ground(at: Vector3, level: float) -> float:
	var from := Vector3(at.x, level + REACH, at.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * REACH * 2.0, 1, _skip))
	return hit.position.y if not hit.is_empty() and absf(hit.position.y - level) <= STEEPEST + 0.25 * absf(at.y - level) else level

func _lay() -> void:
	var wide := SIDES.size()
	var corners := PackedInt32Array()
	for j in centers.size() - 1:
		for i in wide - 1:
			var a := j * wide + i
			corners.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _points
	parts[Mesh.ARRAY_TEX_UV] = _spots
	parts[Mesh.ARRAY_INDEX] = corners
	(mesh as ArrayMesh).clear_surfaces()
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
