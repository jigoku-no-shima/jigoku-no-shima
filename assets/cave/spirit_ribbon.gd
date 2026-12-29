extends MeshInstance3D

const SHADER := preload("res://assets/cave/spirit_ribbon.gdshader")
const LIFT := 0.3

var life := 1.25
var width := 0.34
var step := 0.05
var redraw := 0.0

var _spots: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _strip := ImmediateMesh.new()
var _length := 0.0
var _redraw_left := 0.0

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16.0
	var look := ShaderMaterial.new()
	look.shader = SHADER
	material_override = look

func add_spot(spot: Vector3) -> void:
	if not _spots.is_empty():
		var gap := spot.distance_to(_spots[-1])
		if gap < step:
			return
		_length += gap
	_spots.append(spot)
	_ages.append(0.0)

func _process(delta: float) -> void:
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > life:
		_ages.remove_at(0)
		_spots.remove_at(0)
	_redraw_left -= delta
	if _redraw_left > 0.0:
		return
	_redraw_left = redraw
	_strip.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if _spots.size() < 3 or camera == null:
		return
	var along := _length
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(_spots.size() - 1, -1, -1):
		var old := _ages[i] / life
		var way := _spots[mini(i + 1, _spots.size() - 1)] - _spots[maxi(i - 1, 0)]
		var side := way.cross(camera.global_position - _spots[i]).normalized() * width * (1.0 - old * 0.5)
		var spot := _spots[i] + Vector3.UP * LIFT * old * old
		for edge: float in [0.0, 1.0]:
			_strip.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - old))
			_strip.surface_set_uv(Vector2(along, edge))
			_strip.surface_add_vertex(spot + side * (edge * 2.0 - 1.0))
		if i > 0:
			along -= _spots[i].distance_to(_spots[i - 1])
	_strip.surface_end()
