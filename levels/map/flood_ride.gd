extends Node3D

const LIP := preload("res://assets/rice/foam_lip.gdshader")
const NOISE := preload("res://levels/map/sea_noise.png")
const LIP_CELLS := Vector2i(56, 32)
const LIP_RISES := 2.6
const LIP_FALLS := 12.0
const SETTLE_SECONDS := 0.8
const STREAM_FIRST := -100.0
const CREST_NEXT := -4.0

var fields: Node3D
var _lip: MeshInstance3D
var _power := 0.0
var _settling := false


func _ready() -> void:
	_lip = _make_lip()
	_lip.sorting_offset = CREST_NEXT
	add_child(_lip)
	_sort_streams(STREAM_FIRST)
	tree_exiting.connect(_sort_streams.bind(0.0))


func _sort_streams(offset: float) -> void:
	if fields == null:
		return
	for course: Path3D in fields.courses:
		(course.get_node(^"Water") as GeometryInstance3D).sorting_offset = offset


func settle() -> void:
	_settling = true
	var rest := create_tween()
	rest.tween_interval(SETTLE_SECONDS)
	rest.tween_callback(queue_free)


func _make_lip() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in LIP_CELLS.y + 1:
		for column in LIP_CELLS.x + 1:
			var at := Vector2(column * 2.0 / LIP_CELLS.x - 1.0, float(row) / LIP_CELLS.y)
			tool.set_uv(at)
			tool.add_vertex(Vector3(at.x * 2.0, 0.0, at.y))
	var wide := LIP_CELLS.x + 1
	for row in LIP_CELLS.y:
		for column in LIP_CELLS.x:
			var corner := row * wide + column
			for index: int in [corner, corner + wide, corner + 1, corner + 1, corner + wide, corner + wide + 1]:
				tool.add_index(index)
	var look := ShaderMaterial.new()
	look.shader = LIP
	look.set_shader_parameter(&"sea_noise", NOISE)
	var lip := MeshInstance3D.new()
	lip.mesh = tool.commit()
	lip.material_override = look
	lip.extra_cull_margin = 4.0
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lip


func _process(delta: float) -> void:
	var reach: float = fields.reach()
	var hidden: bool = _settling or fields.is_underground(reach) or get_parent().is_covered(reach)
	_power = move_toward(_power, 0.0 if hidden else 1.0, delta * (LIP_FALLS if hidden and not _settling else LIP_RISES if not hidden else 1.0 / SETTLE_SECONDS))
	_lip.visible = _power > 0.02 and not fields.is_underground(reach)
	if not _lip.visible:
		return
	var at: Vector3 = fields.point_at(reach)
	var way: Vector3 = fields.point_at(reach + 0.5) - fields.point_at(maxf(reach - 0.9, 0.0))
	_lip.global_transform = Transform3D(Basis.looking_at(way * Vector3(1.0, 0.0, 1.0)), at)
	_lip.set_instance_shader_parameter(&"power", _power)
	_lip.set_instance_shader_parameter(&"along", reach)
