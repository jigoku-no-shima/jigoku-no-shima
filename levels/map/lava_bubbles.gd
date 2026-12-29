extends Node

const SHORE_REACH := 3.0
const NEAR := 16.0
const TRIES := 12
const DROPS := 7

@export var lava: MeshInstance3D
@export var shore: Texture2D
@export var skin: Material
@export var amount: int = 7
@export var sizes: Vector2 = Vector2(0.22, 0.55)
@export var pause: Vector2 = Vector2(0.3, 3.5)
@export var min_shore: float = 1.0
@export var drop_mesh: Mesh
@export var drop_motion: ParticleProcessMaterial

var _picture: Image
var _dome := SphereMesh.new()


func _ready() -> void:
	_picture = shore.get_image()
	if _picture.is_compressed():
		_picture.decompress()
	_dome.radius = 1.0
	_dome.height = 2.0
	_dome.radial_segments = 28
	_dome.rings = 14
	_dome.material = skin
	for i in amount:
		var bubble := MeshInstance3D.new()
		bubble.mesh = _dome
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.hide()
		add_child(bubble)
		var drops := GPUParticles3D.new()
		drops.amount = DROPS
		drops.lifetime = 0.9
		drops.one_shot = true
		drops.emitting = false
		drops.explosiveness = 1.0
		drops.draw_pass_1 = drop_mesh
		drops.process_material = drop_motion
		drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drops.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))
		add_child(drops)
		_wait(bubble, drops)


func _wait(bubble: MeshInstance3D, drops: GPUParticles3D) -> void:
	bubble.create_tween().tween_callback(_rise.bind(bubble, drops)).set_delay(randf_range(pause.x, pause.y))


func _rise(bubble: MeshInstance3D, drops: GPUParticles3D) -> void:
	var spot := _open_spot()
	if spot == Vector3.INF:
		_wait(bubble, drops)
		return
	var size := randf_range(sizes.x, sizes.y)
	bubble.global_position = spot
	bubble.rotation.y = randf() * TAU
	bubble.scale = Vector3.ONE * 0.02
	bubble.show()
	var swell := bubble.create_tween()
	swell.tween_property(bubble, ^"scale", Vector3(size, size * 0.55, size), randf_range(1.1, 2.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	swell.tween_property(bubble, ^"scale", Vector3(size * 0.94, size * 0.72, size * 0.94), 0.22).set_trans(Tween.TRANS_SINE)
	swell.tween_property(bubble, ^"scale", Vector3(size * 1.06, size * 0.8, size * 1.06), 0.12)
	swell.tween_callback(_burst.bind(bubble, drops, size))


func _burst(bubble: MeshInstance3D, drops: GPUParticles3D, size: float) -> void:
	drops.global_position = bubble.global_position + Vector3.UP * size * 0.5
	drops.scale = Vector3.ONE * (0.6 + size)
	drops.restart()
	var sink := bubble.create_tween()
	sink.tween_property(bubble, ^"scale", Vector3(size * 1.15, size * 0.16, size * 1.15), 0.1)
	sink.tween_property(bubble, ^"global_position:y", bubble.global_position.y - size * 0.5, 0.22).set_trans(Tween.TRANS_SINE)
	sink.tween_callback(bubble.hide)
	sink.tween_callback(_wait.bind(bubble, drops))


func _open_spot() -> Vector3:
	var eye := get_viewport().get_camera_3d()
	if eye == null or not lava.is_visible_in_tree():
		return Vector3.INF
	var size := (lava.mesh as PlaneMesh).size
	for i in TRIES:
		var way := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * NEAR
		var spot := Vector3(eye.global_position.x + way.x, lava.global_position.y, eye.global_position.z + way.y)
		var at := Vector2(spot.x - lava.global_position.x, spot.z - lava.global_position.z) / size + Vector2(0.5, 0.5)
		if not Rect2(0.0, 0.0, 1.0, 1.0).has_point(at):
			continue
		var pixel := Vector2i(at * Vector2(_picture.get_size())).min(_picture.get_size() - Vector2i.ONE)
		if _picture.get_pixelv(pixel).r * SHORE_REACH > min_shore:
			return spot
	return Vector3.INF
