extends Node3D

const PAINT := preload("res://cine/island/island_paint.gdshader")
const GROUND := preload("res://cine/island/far_island_ground.png")
const STONE := preload("res://assets/terrain/cliff.png")
const LAMP_RISE := 9.0

@export_range(0.0, 1.0) var windows := 0.35

var _paint := ShaderMaterial.new()

@onready var _things: ShaderMaterial = ($Model/Things as MeshInstance3D).mesh.surface_get_material(0)
@onready var _summit: Node3D = $Summit
@onready var _shrines: Array[Node3D] = [$Shrine1, $Shrine2, $Shrine3, $Shrine4, $Shrine5]


func _ready() -> void:
	_paint.shader = PAINT
	_paint.set_shader_parameter(&"ground", GROUND)
	_paint.set_shader_parameter(&"stone", STONE)
	_things.set_shader_parameter(&"grain", STONE)
	($Model/Ground as MeshInstance3D).material_override = _paint
	for part: Node3D in _shrines + ([_summit] as Array[Node3D]):
		part.changed.connect(_light)
	seek(0.0)


func seek(t: float) -> void:
	for part: Node3D in _shrines:
		part.seek(t)
	_summit.seek(t)
	_paint.set_shader_parameter(&"clock", t)
	_things.set_shader_parameter(&"windows", windows)
	_light()


func _light() -> void:
	var lamps := PackedVector4Array()
	for shrine: Node3D in _shrines:
		var at: Vector3 = shrine.position + Vector3.UP * LAMP_RISE
		lamps.append(Vector4(at.x, at.y, at.z, shrine.power()))
	_paint.set_shader_parameter(&"lamps", lamps)
	_paint.set_shader_parameter(&"crater", _summit.power())
