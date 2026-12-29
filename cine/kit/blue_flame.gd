@tool
extends Node3D

const BODY := preload("res://cine/kit/blue_flame.gdshader")
const TRAIL := preload("res://cine/kit/flame_trail.gdshader")
const SPARK := preload("res://cine/kit/flame_spark.gdshader")

const GROUP := &"cine_fire"

const BLUE := {
	&"core": Color(0.86, 1.0, 1.0),
	&"flame": Color(0.2, 0.68, 0.95),
	&"fringe": Color(0.06, 0.2, 0.75),
}
const RED := {
	&"core": Color(1.0, 0.93, 0.7),
	&"flame": Color(1.0, 0.36, 0.1),
	&"fringe": Color(0.62, 0.06, 0.03),
}
const TURNING := {
	&"core": Color(0.96, 0.92, 1.0),
	&"flame": Color(0.6, 0.3, 0.95),
	&"fringe": Color(0.3, 0.07, 0.68),
}
const POINTS := 40
const SPARKS := 26
const SPARK_LIFE := 1.5

@export_range(0.0, 1.0) var strength := 1.0
@export_range(0.0, 1.0) var red := 0.0
@export var trail_seconds := 0.9
@export var trail_width := 0.28
@export var light_energy := 3.0
@export var light_range := 14.0
@export var sway := 0.12

var path: Callable

var _time := 0.0
var _body: MeshInstance3D
var _trail: MeshInstance3D
var _ribbon: ImmediateMesh
var _sparks: MultiMeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 3.0
	_body = _add(MeshInstance3D.new(), BODY)
	_body.mesh = card
	_body.extra_cull_margin = 3.0
	_ribbon = ImmediateMesh.new()
	_trail = _add(MeshInstance3D.new(), TRAIL)
	_trail.mesh = _ribbon
	_trail.material_override.render_priority = -1
	_trail.top_level = true
	_trail.extra_cull_margin = 4.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = card.duplicate()
	many.mesh.size = Vector2.ONE * 2.0
	many.instance_count = SPARKS
	_sparks = _add(MultiMeshInstance3D.new(), SPARK)
	_sparks.multimesh = many
	_sparks.top_level = true
	_sparks.extra_cull_margin = 4.0
	_light = OmniLight3D.new()
	_light.omni_attenuation = 1.3
	add_child(_light)
	seek(_time)


func seek(t: float) -> void:
	_time = t
	if path.is_valid():
		global_position = _at(t)
	if _body == null:
		return
	var pace := (_at(t) - _at(t - 0.12)) / 0.12
	for part: GeometryInstance3D in [_body, _trail, _sparks]:
		var look := part.material_override as ShaderMaterial
		look.set_shader_parameter(&"clock", t)
		look.set_shader_parameter(&"strength", strength)
		for key: StringName in BLUE:
			look.set_shader_parameter(key, _tint(key))
		part.visible = strength > 0.0
	(_body.material_override as ShaderMaterial).set_shader_parameter(&"lean", (pace * 0.11).limit_length(0.75))
	_light.visible = strength > 0.0
	_light.light_color = tone().lerp(Color.WHITE, 0.15)
	_light.light_energy = light_energy * strength * (1.0 + 0.09 * sin(t * 11.0) + 0.07 * sin(t * 17.3 + 1.0))
	_light.omni_range = light_range
	_light.light_specular = 0.2
	_light.position = Vector3.UP * 0.25
	_draw_trail(t)
	_place_sparks(t)


func tone() -> Color:
	return _tint(&"flame")


func _tint(key: StringName) -> Color:
	if red < 0.5:
		return (BLUE[key] as Color).lerp(TURNING[key], red * 2.0)
	return (TURNING[key] as Color).lerp(RED[key], red * 2.0 - 1.0)


func _add(part: GeometryInstance3D, shader: Shader) -> GeometryInstance3D:
	var look := ShaderMaterial.new()
	look.shader = shader
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _at(t: float) -> Vector3:
	if path.is_valid():
		return path.call(t)
	return global_position


func _draw_trail(t: float) -> void:
	_ribbon.clear_surfaces()
	if not path.is_valid() or trail_seconds <= 0.0 or strength <= 0.0:
		return
	var points := PackedVector3Array()
	var length := 0.0
	for index in POINTS + 1:
		var age := trail_seconds * index / POINTS
		var wave := Vector3(sin((t - age) * 5.1), sin((t - age) * 6.7 + 1.0), sin((t - age) * 4.3 + 2.0)) * sway * minf(age * 3.0, 1.0)
		points.append(_at(t - age) + wave + Vector3.UP * (0.02 + age * 0.35))
		if index > 0:
			length += points[index].distance_to(points[index - 1])
	if length < 0.05:
		return
	var run := 0.0
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in POINTS + 1:
		var along := points[maxi(index - 1, 0)] - points[mini(index + 1, POINTS)]
		if index > 0:
			run += points[index].distance_to(points[index - 1])
		var part := float(index) / POINTS
		for side: float in [-1.0, 1.0]:
			_ribbon.surface_set_normal(along.normalized())
			_ribbon.surface_set_uv(Vector2(side, part))
			_ribbon.surface_set_uv2(Vector2(trail_width * strength * (1.0 - part * 0.6) * smoothstep(-0.12, 0.2, part), run))
			_ribbon.surface_add_vertex(points[index])
	_ribbon.surface_end()


func _place_sparks(t: float) -> void:
	var many := _sparks.multimesh
	for index in SPARKS:
		var turn := t / SPARK_LIFE + float(index) / SPARKS
		var beat := floori(turn)
		var age := (turn - beat) * SPARK_LIFE
		var dice := RandomNumberGenerator.new()
		dice.seed = beat * 1009 + index * 31
		var off := Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-0.2, 1.0), dice.randf_range(-1.0, 1.0))
		var spot := _at(t - age) + off * 0.22 + off * age * 0.32 + Vector3.UP * age * 0.55
		spot += Vector3(sin(age * 5.0 + index), 0.0, cos(age * 4.0 + index)) * 0.08 * age
		var size := dice.randf_range(0.025, 0.065) * smoothstep(0.0, 0.1, age) * (1.0 - age / SPARK_LIFE)
		many.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * maxf(size, 0.0001)), spot))
