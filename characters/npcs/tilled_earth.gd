## A strip of ground that opens under a hoe and slowly closes again
extends MeshInstance3D

const LOOK := preload("res://assets/village/tilled_earth.gdshader")
const PAINT := preload("res://assets/terrain/dirt.png")
const FINE := 0.028
const COARSE := 0.35
const FLOOR := 1
const ABOVE := 0.006
const STAYS := 14.0
const HEALS := 55.0

var size := Vector2(4.6, 0.7)

var _cells: Vector2i
var _image: Image
var _texture: ImageTexture
var _look := ShaderMaterial.new()
var _now := 0.0
var _noise := FastNoiseLite.new()


## Lays the strip on the ground, long along its own x
func lay(skip: Array[RID]) -> bool:
	_cells = Vector2i(roundi(size.x / FINE), roundi(size.y / FINE))
	var rough := Vector2i(ceili(size.x / COARSE), 3)
	var space := get_world_3d().direct_space_state
	var ground: Array[float] = []
	for y in rough.y + 1:
		for x in rough.x + 1:
			var at := global_transform * Vector3((float(x) / rough.x - 0.5) * size.x, 0.0, (float(y) / rough.y - 0.5) * size.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, FLOOR, skip))
			if hit.is_empty():
				return false
			ground.append(to_local(hit.position).y)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _cells.y + 1:
		for x in _cells.x + 1:
			var uv := Vector2(float(x) / _cells.x, float(y) / _cells.y)
			var spot := Vector2(uv.x * rough.x, uv.y * rough.y)
			var cell := Vector2i(mini(int(spot.x), rough.x - 1), mini(int(spot.y), rough.y - 1))
			var part := spot - Vector2(cell)
			var row := rough.x + 1
			var i := cell.y * row + cell.x
			var high := lerpf(lerpf(ground[i], ground[i + 1], part.x), lerpf(ground[i + row], ground[i + row + 1], part.x), part.y)
			tool.set_uv(uv)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3((uv.x - 0.5) * size.x, high + ABOVE, (uv.y - 0.5) * size.y))
	for y in _cells.y:
		for x in _cells.x:
			var i := y * (_cells.x + 1) + x
			for corner in [i, i + 1, i + _cells.x + 1, i + 1, i + _cells.x + 2, i + _cells.x + 1]:
				tool.add_index(corner)
	mesh = tool.commit()
	custom_aabb = mesh.get_aabb().grow(0.15)
	_image = Image.create_empty(_cells.x + 1, _cells.y + 1, false, Image.FORMAT_RGBAF)
	_image.fill(Color(0.0, 0.0, -1000.0, 1.0))
	_texture = ImageTexture.create_from_image(_image)
	_look.shader = LOOK
	_look.set_shader_parameter(&"paint", PAINT)
	_look.set_shader_parameter(&"state", _texture)
	_look.set_shader_parameter(&"size", size)
	_look.set_shader_parameter(&"stays", STAYS)
	_look.set_shader_parameter(&"heals", HEALS)
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_noise.frequency = 9.0
	_noise.seed = randi()
	return true


func _process(delta: float) -> void:
	_now += delta
	if mesh != null:
		_look.set_shader_parameter(&"now", _now)


## Opens a hole at a world point and throws its earth back along a world direction
func strike(at: Vector3, back: Vector3) -> void:
	if mesh == null:
		return
	var hole := _flat(to_local(at))
	var pull := _flat(global_basis.inverse() * back).normalized()
	var across := pull.orthogonal()
	for y in _cells.y + 1:
		for x in range(maxi(int((hole.x - 0.4 + size.x * 0.5) / FINE), 0), mini(int((hole.x + 0.4 + size.x * 0.5) / FINE), _cells.x) + 1):
			var spot := Vector2(x * FINE - size.x * 0.5, y * FINE - size.y * 0.5)
			var from := spot - hole
			var u := from.dot(pull)
			var v := from.dot(across)
			var ragged := _noise.get_noise_2dv(spot)
			var fine := _noise.get_noise_2dv(spot * 2.7)
			var pit := exp(-(pow((u - 0.02) / 0.085, 2.0) + pow(v / 0.075, 2.0)))
			var heap := exp(-(pow((u - 0.17) / 0.075, 2.0) + pow(v / 0.12, 2.0)))
			var banks := exp(-(pow((u - 0.04) / 0.13, 2.0) + pow((absf(v) - 0.135) / 0.05, 2.0)))
			var touched := clampf(1.25 - Vector2(u - 0.07, v * 0.95).length() / 0.24 + ragged * 0.5, 0.0, 1.0)
			if touched <= 0.0:
				continue
			var earth := _image.get_pixel(x, y)
			var left := 1.0 - smoothstep(STAYS, HEALS, _now - earth.b)
			var high := earth.r * left * (1.0 - 0.95 * pit) + (heap * 0.05 + banks * 0.04) * (1.0 + ragged * 0.9 + fine * 0.7)
			var edge := smoothstep(0.0, 0.5, touched)
			_image.set_pixel(x, y, Color(clampf(lerpf(earth.r * left, high, edge), 0.0, 0.085), maxf(earth.g * left, touched), lerpf(maxf(earth.b, _now - HEALS), _now, edge), 1.0))
	_texture.update(_image)


func is_open_at(at: Vector3) -> bool:
	if mesh == null:
		return false
	var spot := _flat(to_local(at)) + size * 0.5
	var earth := _image.get_pixel(clampi(roundi(spot.x / FINE), 0, _cells.x), clampi(roundi(spot.y / FINE), 0, _cells.y))
	return earth.g > 0.4 and _now - earth.b < HEALS


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
