extends Node

const CELLS := 24
const SIDE := 60.0
const EVERY := 0.25

@export var terrain: Terrain3D
@export var air: Array[GPUParticles3D] = []

var _wait := 0.0
var _image := Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RF)
var _ground := ImageTexture.create_from_image(_image)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not air[0].emitting:
		return
	_wait = EVERY
	var middle := air[0].global_position
	var corner := Vector2(middle.x, middle.z) - Vector2.ONE * SIDE * 0.5
	for y in CELLS:
		for x in CELLS:
			var spot := corner + (Vector2(x, y) + Vector2.ONE * 0.5) * SIDE / CELLS
			var land := terrain.data.get_height(Vector3(spot.x, 0.0, spot.y))
			_image.set_pixel(x, y, Color(middle.y if is_nan(land) else land, 0.0, 0.0))
	_ground.update(_image)
	var area := Vector4(corner.x, corner.y, SIDE, SIDE)
	for particles in air:
		for look: Material in [particles.process_material, particles.draw_pass_1.surface_get_material(0)]:
			if look is ShaderMaterial:
				look.set_shader_parameter(&"ground", _ground)
				look.set_shader_parameter(&"ground_area", area)
