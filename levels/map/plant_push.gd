extends Node

const SPOTS := 24
const STEP := 0.55
const NEAR := 0.8
const LEAD := 0.08
const PULL := 95.0
const CALM := 6.0
const RUSTLE := 6.0
const GROUP := &"plant_push"

@export var terrain: Terrain3D
@export var also: Array[ShaderMaterial] = []
@export var view: float = 24.0

var _looks: Array[ShaderMaterial] = []
var _spots: PackedVector4Array = []
var _speeds: PackedFloat32Array = []


func _ready() -> void:
	add_to_group(GROUP)
	_looks.assign(also)
	for i in terrain.assets.get_mesh_count():
		var plant := terrain.assets.get_mesh_asset(i)
		var mesh := plant.get_mesh()
		for surface in mesh.get_surface_count():
			var look := (plant.material_override if plant.material_override != null else mesh.surface_get_material(surface)) as ShaderMaterial
			if look != null and not look in _looks and _bends(look):
				_looks.append(look)


func rustle(at: Vector3) -> void:
	if _spots.size() < SPOTS:
		_spots.append(Vector4(at.x, at.y, at.z, 0.0))
		_speeds.append(RUSTLE)


func _exit_tree() -> void:
	_spots.clear()
	_send()


func _physics_process(delta: float) -> void:
	var walkers := _walkers()
	for walker in walkers:
		if _spots.size() < SPOTS and _gap(walker) > STEP:
			_spots.append(Vector4(walker.x, walker.y, walker.z, 0.0))
			_speeds.append(0.0)
	if _spots.is_empty():
		return
	for i in range(_spots.size() - 1, -1, -1):
		var spot := _spots[i]
		var pressed := false
		for walker in walkers:
			pressed = pressed or walker.distance_to(Vector3(spot.x, spot.y, spot.z)) < NEAR
		_speeds[i] += ((1.0 if pressed else 0.0) - spot.w) * PULL * delta - _speeds[i] * CALM * delta
		spot.w += _speeds[i] * delta
		_spots[i] = spot
		if not pressed and absf(spot.w) < 0.02 and absf(_speeds[i]) < 0.2:
			_spots.remove_at(i)
			_speeds.remove_at(i)
	_send()


func _walkers() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return found
	for body: Node in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var walker := body as CharacterBody3D
		if walker != null and walker.is_visible_in_tree() and walker.global_position.distance_to(camera.global_position) < view:
			found.append(walker.global_position + walker.velocity * LEAD)
	return found


func _gap(walker: Vector3) -> float:
	var nearest := INF
	for spot in _spots:
		nearest = minf(nearest, walker.distance_to(Vector3(spot.x, spot.y, spot.z)))
	return nearest


func _bends(look: ShaderMaterial) -> bool:
	return look.shader.get_shader_uniform_list().any(func(item: Dictionary) -> bool: return item.name == "walk_count")


func _send() -> void:
	var area := Vector3.ZERO
	if not _spots.is_empty():
		var box := Rect2(_spots[0].x, _spots[0].z, 0.0, 0.0)
		for spot in _spots:
			box = box.expand(Vector2(spot.x, spot.z))
		area = Vector3(box.get_center().x, box.get_center().y, box.size.length() * 0.5 + 1.6)
	for look in _looks:
		look.set_shader_parameter(&"walk_count", _spots.size())
		look.set_shader_parameter(&"walk_area", area)
		look.set_shader_parameter(&"walk_spots", _spots)
