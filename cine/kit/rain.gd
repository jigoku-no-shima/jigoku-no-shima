@tool
extends Node3D

const DROPS := preload("res://cine/kit/rain.gdshader")
const SHEET := preload("res://cine/kit/rain_sheet.gdshader")
const SKY := &"cine_sky"
const NEAR := 2600
const FAR := 6500

@export_range(0.0, 1.0) var amount := 1.0
@export var wind := Vector3(6.0, 0.0, 2.0)
@export var speed := 17.0

var _time := 0.0
var _looks: Array[ShaderMaterial] = []
var _parts: Array[GeometryInstance3D] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 1000
	_add_drops(NEAR, 0, Vector3(14.0, 10.0, 14.0), 0.009, 0.5)
	_add_drops(FAR, NEAR, Vector3(46.0, 26.0, 46.0), 0.014, 0.42)
	_add_sheet(48.0, 0.0)
	_add_sheet(110.0, 1.0)
	_apply()


func _process(_delta: float) -> void:
	_apply()


func seek(t: float) -> void:
	_time = t
	_apply()


func _add_drops(count: int, first: int, room: Vector3, width: float, strength: float) -> void:
	var streak := QuadMesh.new()
	streak.size = Vector2(2.0, 1.0)
	streak.center_offset = Vector3(0.0, 0.5, 0.0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = streak
	many.instance_count = count
	many.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	var look := _add(part, DROPS)
	look.set_shader_parameter(&"first", first)
	look.set_shader_parameter(&"room", room)
	look.set_shader_parameter(&"width", width)
	look.set_shader_parameter(&"strength", strength)


func _add_sheet(radius: float, shift: float) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 3.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 48
	tube.rings = 1
	var part := MeshInstance3D.new()
	part.mesh = tube
	part.scale = Vector3.ONE * radius
	var look := _add(part, SHEET)
	look.set_shader_parameter(&"radius", radius)
	look.set_shader_parameter(&"shift", shift)


func _add(part: GeometryInstance3D, shader: Shader) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.top_level = true
	add_child(part)
	_looks.append(look)
	_parts.append(part)
	return look


func _apply() -> void:
	if _parts.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var sky := get_tree().get_first_node_in_group(SKY)
	var air: Dictionary = sky.air() if sky != null else {}
	for index in _parts.size():
		var part := _parts[index]
		var look := _looks[index]
		part.visible = amount > 0.0
		if part is MeshInstance3D:
			part.global_position = eye
		for key: StringName in air:
			look.set_shader_parameter(key, air[key])
		look.set_shader_parameter(&"clock", _time)
		look.set_shader_parameter(&"amount", amount)
		look.set_shader_parameter(&"eye", eye)
		look.set_shader_parameter(&"fall", wind + Vector3.DOWN * speed)
		look.set_shader_parameter(&"slant", Vector2(wind.x, wind.z).length() / speed)
