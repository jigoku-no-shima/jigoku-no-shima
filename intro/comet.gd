extends MeshInstance3D

const POINTS := 90

@export var seconds := 1.5
@export var from_time := 0.0

var path: Callable
var strength := 0.0

var _ribbon := ImmediateMesh.new()


func _ready() -> void:
	mesh = _ribbon


func seek(t: float) -> void:
	_ribbon.clear_surfaces()
	visible = strength > 0.0 and t > from_time + 0.02
	if not visible:
		return
	var span := minf(seconds, t - from_time)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in POINTS + 1:
		var part := float(index) / POINTS
		var then := t - span * part
		var place: Vector3 = path.call(then)
		var along := ((path.call(then + 0.01) as Vector3) - place).normalized()
		for side: float in [-1.0, 1.0]:
			_ribbon.surface_set_normal(along)
			_ribbon.surface_set_uv(Vector2(side, part))
			_ribbon.surface_set_uv2(Vector2(then, 0.0))
			_ribbon.surface_add_vertex(place)
	_ribbon.surface_end()
	var look := material_override as ShaderMaterial
	look.set_shader_parameter(&"clock", t)
	look.set_shader_parameter(&"strength", strength)


func tint(colors: Dictionary) -> void:
	for key: StringName in colors:
		(material_override as ShaderMaterial).set_shader_parameter(key, colors[key])
