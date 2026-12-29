extends MeshInstance3D

const SHADER := preload("res://characters/enemies/onibi/spirit_burst.gdshader")
const LIGHT_COLOR := Color(0.408, 0.816, 0.847)

var size := 0.7
var seconds := 0.4
var energy := 3.0

var _look := ShaderMaterial.new()

func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	mesh = quad
	scale = Vector3.ONE * size
	custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = SHADER
	_look.set_shader_parameter(&"seed", randf() * 50.0)
	material_override = _look
	var light := OmniLight3D.new()
	light.light_color = LIGHT_COLOR
	light.light_energy = energy
	light.omni_range = size * 5.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 25.0
	light.distance_fade_length = 10.0
	add_child(light)
	var tween := create_tween().set_parallel()
	tween.tween_method(_set_progress, 0.0, 1.0, seconds)
	tween.tween_property(light, ^"light_energy", 0.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(queue_free)

func _set_progress(value: float) -> void:
	_look.set_shader_parameter(&"progress", value)
