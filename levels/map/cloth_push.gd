## Curtains, laundry and banners swing aside for whoever walks through or hits them, then swing back
extends Node

const SOUND := preload("res://assets/sfx/life/cloth.tres")
const Spot := preload("res://systems/audio/spot_sound.gd")
const LOOKS: Array[String] = ["painted_cloth.gdshader", "cloth.gdshader", "kit_hanging.gdshader"]
const LOOSE: Array[String] = ["laundry_white", "laundry_maroon", "rope_stone_paper", "rope_seal_paper", "rope_seal_ink_red", "rope_seal_ink_black"]
const FLAGS: Array[String] = ["banner_red", "banner_blue", "banner_torn", "banner_snapped", "banner_burnt"]
const LEAST_LOOSE := 0.01
const BODY := 0.24
const HAIR := 0.06
const MOST := 0.9
const AIR_REACH := 0.95
const AIR := 0.55
const HEARD := 0.3
const FULL_SPEED := 5.0
const FOLLOW := 40.0
const PULL := 42.0
const CALM := 3.2
const BLOW := 7.5
const BLOW_REACH := 0.75
const BLOW_GAP_MSEC := 350
const QUIET_MSEC := 700
const HEAR := 14.0
const LOOK_EVERY := 6
const ROPE := Vector2(-0.26, 0.01)
const ROPE_NEAR := 0.52
const ROPE_UNDER := 0.3
const ROPE_GIVES := Vector2(0.17, 0.05)
const ROPE_SWAYS := 0.04
const ROPE_PULL := 160.0
const ROPE_CALM := 7.0
const HERO_ONLY := 1 << 10

@export var view: float = 26.0

class Cloth:
	var meshes: Array[MeshInstance3D] = []
	var box: AABB
	var spot := Vector3.ZERO
	var swing := 0.0
	var speed := 0.0
	var way := 0.0
	var half := 0.0
	var bow := Vector2.ZERO
	var bow_speed := Vector2.ZERO
	var hit_at := -10000
	var heard_at := -10000

var _cloths: Array[Cloth] = []
var _moving: Array[Cloth] = []
var _boxes: Dictionary[Mesh, AABB] = {}
var _hitboxes: Dictionary[Node3D, Array] = {}
var _sizes: Dictionary[Node3D, Vector2] = {}


func _ready() -> void:
	_collect.call_deferred()


func _collect() -> void:
	for mesh: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		var box := _loose_box(mesh)
		if box.size == Vector3.ZERO:
			continue
		var above := mesh.get_parent() as MeshInstance3D
		if above != null and not _cloths.is_empty() and _cloths[-1].meshes[0] == above:
			_cloths[-1].meshes.append(mesh)
			continue
		var cloth := Cloth.new()
		cloth.meshes.append(mesh)
		cloth.box = box
		var look := mesh.get_active_material(0) as ShaderMaterial
		if look != null and look.get_shader_parameter(&"rope_half") != null:
			cloth.half = look.get_shader_parameter(&"rope_half")
		_cloths.append(cloth)


func _loose_box(mesh: MeshInstance3D) -> AABB:
	if mesh.mesh == null:
		return AABB()
	if _boxes.has(mesh.mesh):
		return _boxes[mesh.mesh]
	var box := AABB()
	for surface in mesh.mesh.get_surface_count():
		var look := mesh.get_active_material(surface) as ShaderMaterial
		if look == null or look.shader == null:
			continue
		var kind := look.shader.resource_path.get_file()
		var flag := _is_flag(mesh)
		if not flag and (kind not in LOOKS or (kind == "cloth.gdshader" and look.resource_path.get_file().get_basename() not in LOOSE)):
			continue
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if flag else PackedColorArray()
		for i in spots.size():
			if flag and colors[i].a < LEAST_LOOSE:
				continue
			box = AABB(spots[i], Vector3.ONE * 0.001) if box.size == Vector3.ZERO else box.expand(spots[i])
	_boxes[mesh.mesh] = box
	return box


func _is_flag(mesh: MeshInstance3D) -> bool:
	return FLAGS.any(func(flag: String) -> bool: return mesh.name.begins_with(flag))


func _physics_process(delta: float) -> void:
	var looks := Engine.get_physics_frames() % LOOK_EVERY == 0
	if not looks and _moving.is_empty():
		return
	var walkers := _walkers()
	if looks:
		for walker in walkers:
			for cloth in _cloths:
				if is_instance_valid(cloth.meshes[0]) and cloth.meshes[0].global_position.distance_squared_to(walker.global_position) < 36.0 and cloth not in _moving:
					_moving.append(cloth)
	for i in range(_moving.size() - 1, -1, -1):
		var cloth := _moving[i]
		if not is_instance_valid(cloth.meshes[0]):
			_moving.remove_at(i)
			_cloths.erase(cloth)
		elif not _move(cloth, walkers, delta):
			_moving.remove_at(i)


func _move(cloth: Cloth, walkers: Array[CharacterBody3D], delta: float) -> bool:
	var mesh := cloth.meshes[0]
	var wanted := 0.0
	var close := false
	for walker in walkers:
		var here := mesh.global_transform.affine_inverse() * walker.global_position
		close = close or walker.global_position.distance_squared_to(mesh.global_position) < 36.0
		_take_blows(cloth, walker)
		var push := _push_of(cloth, walker, here)
		if absf(push) > absf(wanted):
			wanted = push
			cloth.spot = walker.global_position
	if wanted != 0.0:
		if absf(cloth.swing) < 0.12 and absf(wanted) > HEARD:
			_rustle(cloth, -13.0)
		var share := 1.0 - exp(-FOLLOW * delta)
		var before := cloth.swing
		if absf(wanted) > absf(cloth.swing) or signf(wanted) != signf(cloth.swing):
			cloth.swing = lerpf(cloth.swing, wanted, share)
			cloth.speed = clampf((cloth.swing - before) / delta, -4.0, 4.0)
		else:
			_swing_back(cloth, delta)
	else:
		_swing_back(cloth, delta)
	if absf(cloth.swing) < 0.004 and absf(cloth.speed) < 0.05 and wanted == 0.0:
		cloth.swing = 0.0
		cloth.speed = 0.0
		cloth.way = 0.0
	if cloth.half > 0.0:
		_bend_rope(cloth, walkers, delta)
	_send(cloth)
	return close or cloth.swing != 0.0 or cloth.bow != Vector2.ZERO


func _bend_rope(cloth: Cloth, walkers: Array[CharacterBody3D], delta: float) -> void:
	var wanted := Vector2(cloth.swing * ROPE_SWAYS, 0.0)
	for walker in walkers:
		if walker is Player:
			walker.collision_mask |= HERO_ONLY
		var here := cloth.meshes[0].global_transform.affine_inverse() * walker.global_position
		if absf(here.x) > cloth.half or here.y > ROPE.y or here.y + _size_of(walker).y < ROPE.x or absf(here.z) > ROPE_NEAR:
			continue
		if absf(here.z) < ROPE_UNDER:
			wanted.y = ROPE_GIVES.y
		else:
			wanted.x = -signf(here.z) * minf(ROPE_NEAR - absf(here.z), ROPE_GIVES.x)
	cloth.bow_speed += ((wanted - cloth.bow) * ROPE_PULL - cloth.bow_speed * ROPE_CALM) * delta
	cloth.bow += cloth.bow_speed * delta
	if wanted == Vector2.ZERO and cloth.bow.length() < 0.001 and cloth.bow_speed.length() < 0.01:
		cloth.bow = Vector2.ZERO
		cloth.bow_speed = Vector2.ZERO


func _swing_back(cloth: Cloth, delta: float) -> void:
	cloth.speed += (-cloth.swing * PULL - cloth.speed * CALM) * delta
	cloth.swing = clampf(cloth.swing + cloth.speed * delta, -MOST, MOST)


## How far this body swings the cloth, from -MOST to MOST along its own Z. 0 if it does not touch it
func _push_of(cloth: Cloth, walker: CharacterBody3D, here: Vector3) -> float:
	var box := cloth.box
	var size := _size_of(walker)
	var middle := box.get_center()
	var beside := absf(here.x - middle.x) - box.size.x * 0.5
	var through := here.z - middle.z
	if beside > size.x or absf(through) > 1.4:
		return 0.0
	var speed := (cloth.meshes[0].global_basis.inverse() * walker.velocity).z
	if cloth.way == 0.0 or absf(through) > size.x + MOST * box.size.y:
		cloth.way = -signf(through) if absf(speed) < 0.3 else signf(speed)
	var ahead := through * cloth.way + size.x
	var top := here.y + size.y
	var clear := box.position.y - top
	if ahead <= 0.0 or here.y > box.end.y:
		return 0.0
	if clear > 0.0:
		var breath := clampf(1.0 - clear / AIR_REACH, 0.0, 1.0) * clampf(absf(speed) / FULL_SPEED, 0.0, 1.0)
		return cloth.way * AIR * breath if ahead < size.x * 3.0 else 0.0
	var slack := clampf(box.end.y - minf(top, box.end.y - 0.1), 0.1, box.size.y)
	var length := box.size.y if not _is_flag(cloth.meshes[0]) else box.size.x
	if _is_flag(cloth.meshes[0]):
		slack = length
	if ahead > length * MOST + size.x:
		return 0.0
	return cloth.way * clampf(ahead / slack, 0.0, MOST)


func _size_of(walker: CharacterBody3D) -> Vector2:
	if not _sizes.has(walker):
		var size := Vector2(BODY, 1.0)
		for child in walker.get_children():
			var body := child as CollisionShape3D
			if body != null and body.shape is CapsuleShape3D:
				var capsule := body.shape as CapsuleShape3D
				size = Vector2(maxf(capsule.radius * 0.6, BODY), body.position.y + capsule.height * 0.5 + HAIR)
		_sizes[walker] = size
		walker.tree_exiting.connect(_forget.bind(walker), CONNECT_ONE_SHOT)
	return _sizes[walker]


func _forget(walker: Node3D) -> void:
	_sizes.erase(walker)
	_hitboxes.erase(walker)


func _take_blows(cloth: Cloth, walker: CharacterBody3D) -> void:
	if not _hitboxes.has(walker):
		_hitboxes[walker] = walker.find_children("*", "HitboxComponent", true, false)
	for hitbox: HitboxComponent in _hitboxes[walker]:
		if not is_instance_valid(hitbox) or not hitbox.monitoring or Time.get_ticks_msec() - cloth.hit_at < BLOW_GAP_MSEC:
			continue
		var shape := hitbox.get_child(0) as Node3D
		var at := shape.global_position if shape != null else hitbox.global_position
		var local := cloth.meshes[0].global_transform.affine_inverse() * at
		if cloth.box.grow(BLOW_REACH).has_point(local):
			cloth.hit_at = Time.get_ticks_msec()
			cloth.spot = at
			var from := cloth.meshes[0].global_basis.inverse() * (at - walker.global_position)
			cloth.speed += BLOW * (signf(from.z) if absf(from.z) > 0.05 else 1.0) * clampf(absf(from.normalized().z), 0.45, 1.0)
			_rustle(cloth, -9.0)


func _rustle(cloth: Cloth, loudness: float) -> void:
	var now := Time.get_ticks_msec()
	if now - cloth.heard_at < QUIET_MSEC:
		return
	cloth.heard_at = now
	Spot.play_at(self, SOUND, cloth.meshes[0].to_global(cloth.box.get_center()), HEAR, loudness)


func _send(cloth: Cloth) -> void:
	for mesh in cloth.meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(&"shove", Vector4(cloth.spot.x, cloth.spot.y, cloth.spot.z, cloth.swing))
			if cloth.half > 0.0:
				mesh.set_instance_shader_parameter(&"bow", cloth.bow)


func _walkers() -> Array[CharacterBody3D]:
	var found: Array[CharacterBody3D] = []
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return found
	for body: Node in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var walker := body as CharacterBody3D
		if walker != null and walker.is_visible_in_tree() and walker.global_position.distance_to(camera.global_position) < view:
			found.append(walker)
	return found
