## One body of liquid slime along a line of points: his gush, his spit and the splash where they land
extends MeshInstance3D

const LOOK := preload("res://characters/enemies/akaname_giant/slime_stream.gdshader")
const SPOTS := 16
const RINGS := 46
const SIDES := 14

static var _shape: ArrayMesh

var _look := look()

static func shape() -> ArrayMesh:
	if _shape != null:
		return _shape
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS:
		for side in SIDES + 1:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(float(side) / SIDES, float(ring) / (RINGS - 1)))
			tool.add_vertex(Vector3.ZERO)
	for ring in RINGS - 1:
		for side in SIDES:
			var at := ring * (SIDES + 1) + side
			for corner: int in [at, at + 1, at + SIDES + 1, at + 1, at + SIDES + 2, at + SIDES + 1]:
				tool.add_index(corner)
	_shape = tool.commit()
	return _shape

static func look() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = LOOK
	return made

func _init() -> void:
	mesh = shape()
	material_override = _look
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	hide()

## Each spot is a place and how thick the slime is there; born tells its lumps apart as they move along
func lay(spots: PackedVector4Array, born: PackedFloat32Array, floor_y: float, spreads := 1.4) -> void:
	global_transform = Transform3D.IDENTITY
	_look.set_shader_parameter(&"spots", spots)
	_look.set_shader_parameter(&"born", born)
	_look.set_shader_parameter(&"floor_y", floor_y)
	_look.set_shader_parameter(&"spreads", spreads)
	show()
