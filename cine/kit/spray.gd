@tool
extends Node3D

const DROPS := preload("res://cine/kit/spray.gdshader")
const MIST := preload("res://cine/kit/spray_mist.gdshader")

@export var start := 0.0
@export var life := 1.6
@export var power := 8.5
@export var spread := 0.6
@export var breadth := 1.6
@export var drop_size := 0.15
@export var mist_size := 1.35
@export_range(0.0, 1.0) var mist := 0.85
@export var drops := 260
@export var puffs := 26
@export var seed_value := 1

var _time := 0.0
var _parts: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var bead := SphereMesh.new()
	bead.radial_segments = 5
	bead.rings = 2
	bead.radius = 0.5
	bead.height = 1.0
	_add(bead, drops, DROPS)
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 2.0
	_add(card, puffs, MIST)
	seek(_time)


func seek(t: float) -> void:
	_time = t
	var age := t - start
	for index in _parts.size():
		var part := _parts[index]
		part.visible = age > 0.0 and age < life * 1.25
		var look := part.material_override as ShaderMaterial
		look.set_shader_parameter(&"age", age)
		look.set_shader_parameter(&"life", life)
		look.set_shader_parameter(&"power", power)
		look.set_shader_parameter(&"spread", spread)
		look.set_shader_parameter(&"breadth", breadth)
		look.set_shader_parameter(&"seed", seed_value)
		look.set_shader_parameter(&"size", drop_size if index == 0 else mist_size)
		look.set_shader_parameter(&"strength", mist)


func _add(shape: Mesh, count: int, shader: Shader) -> void:
	var look := ShaderMaterial.new()
	look.shader = shader
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape
	many.instance_count = count
	for index in count:
		many.set_instance_transform(index, Transform3D.IDENTITY)
	many.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_parts.append(part)
