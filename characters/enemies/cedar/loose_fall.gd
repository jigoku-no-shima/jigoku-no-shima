## Leaves, petals, clods and drops that fall, land on the real ground of the map and stay lying there for a while
extends RefCounted

const FALL := preload("res://characters/enemies/cedar/loose_fall.gdshader")
const Debris := preload("res://systems/combat/debris.gd")
const EARTH := Color(0.3, 0.21, 0.13)
const REACH := AABB(Vector3(-14.0, -8.0, -14.0), Vector3(28.0, 18.0, 28.0))
const ALL_WITHIN := 0.12
const FROZEN := 0.79

static var _land: Texture2D
static var _area := Vector3.ZERO
static var _of: WeakRef


static func make(count: int, seconds: float, burst: bool, box: Vector3, speed: Vector2) -> GPUParticles3D:
	var bits := GPUParticles3D.new()
	var motion := ShaderMaterial.new()
	motion.shader = FALL
	motion.set_shader_parameter(&"box", box)
	motion.set_shader_parameter(&"speed", speed)
	know_ground(motion)
	bits.process_material = motion
	bits.amount = count
	bits.lifetime = seconds
	bits.one_shot = burst
	bits.explosiveness = 1.0 - ALL_WITHIN / seconds if burst else 0.0
	bits.local_coords = false
	bits.visibility_aabb = REACH
	bits.emitting = false
	return bits


## Clods that fly up, drop and lie on the grass until they crumble away
static func clods(count: int, seconds: float, size: Vector3, speed: Vector2, box: Vector3, rising := 1.0) -> GPUParticles3D:
	return heavy(Debris.pick(Debris.Kind.CLOD, size), Debris.look(EARTH, 14.0), count, seconds, speed, box, rising, size.y * 0.3)


static func heavy(mesh: Mesh, look: Material, count: int, seconds: float, speed: Vector2, box: Vector3, rising: float, lying: float) -> GPUParticles3D:
	var bits := make(count, seconds, true, box, speed)
	var values := {&"rising": rising, &"pull": 9.8, &"drag": 0.15, &"flutter": 0.0, &"sizes": Vector2(0.45, 1.25), &"spin": 0.75, &"spin_most": FROZEN, &"lying": lying, &"grows": 0.002, &"fades": 0.25}
	for key: StringName in values:
		(bits.process_material as ShaderMaterial).set_shader_parameter(key, values[key])
	bits.draw_pass_1 = mesh
	bits.material_override = look
	return bits


static func throw(parent: Node, at: Vector3, bits: GPUParticles3D) -> void:
	bits.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(bits)
	bits.global_position = at
	bits.finished.connect(bits.queue_free)
	bits.restart()


static func know_ground(motion: ShaderMaterial) -> void:
	_measure()
	motion.set_shader_parameter(&"heights", _land)
	motion.set_shader_parameter(&"land", _area)


static func _measure() -> void:
	if _of != null and is_instance_valid(_of.get_ref()):
		return
	_area = Vector3.ZERO
	_land = null
	var terrain := (Engine.get_main_loop() as SceneTree).root.find_child("Terrain3D", true, false) as Terrain3D
	if terrain == null or terrain.data == null or terrain.data.get_region_count() == 0:
		return
	_of = weakref(terrain)
	var places: Array[Vector2i] = terrain.data.get_region_locations()
	var box := Rect2i(places[0], Vector2i.ONE)
	for place in places:
		box = box.merge(Rect2i(place, Vector2i.ONE))
	var part := terrain.region_size as int
	var side := maxi(box.size.x, box.size.y) * part
	var whole := Image.create_empty(side, side, false, Image.FORMAT_RF)
	for place in places:
		var heights: Image = terrain.data.get_height_maps()[terrain.data.get_region_id(place)]
		whole.blit_rect(heights, Rect2i(0, 0, part, part), (place - box.position) * part)
	_land = ImageTexture.create_from_image(whole)
	_area = Vector3(box.position.x * part, box.position.y * part, side)
