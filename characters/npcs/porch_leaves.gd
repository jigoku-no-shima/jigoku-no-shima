## Fallen leaves that a broom pushes along the boards and off the edge
extends MultiMeshInstance3D

const MANY := 56
const NEAR := 20.0
const REACH := 0.36
const LOW := 0.1
const SIZE := 0.056
const FLOOR := 1
const TREADS := 8192
const RISE := 0.05
const COLORS: Array[Color] = [Color(0.95, 0.36, 0.1), Color(1.0, 0.55, 0.14), Color(0.8, 0.22, 0.09), Color(1.0, 0.74, 0.26)]
const END := Vector3(0.0, 0.0, -0.6)
const RESTS := Vector2(5.0, 11.0)

class Leaf:
	var at: Vector3
	var speed := Vector3.ZERO
	var yaw := 0.0
	var tilt := 0.0
	var turn := 0.0
	var size := 1.0
	var rests := INF
	var ground := 0.0
	var still := false
	var sway := 0.0

@export var broom_name := "broom"

var _leaves: Array[Leaf] = []
var _home: Transform3D
var _into: Transform3D
var _broom: Node3D
var _tip := Vector3.INF
var _along := Vector3.ZERO
var _fallen: Leaf
var _npc: NPC


func lay(home: Transform3D) -> void:
	_npc = get_parent()
	_home = home
	_into = home.affine_inverse()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_broom = _npc.find_child(broom_name, true, false) as Node3D
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _leaf_mesh()
	multimesh.instance_count = MANY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = home * AABB(Vector3(-4, -2, -3), Vector3(8, 5, 9))
	for i in MANY:
		var leaf := Leaf.new()
		leaf.size = randf_range(0.7, 1.15)
		leaf.sway = randf() * TAU
		_leaves.append(leaf)
		multimesh.set_instance_color(i, COLORS[i % COLORS.size()].darkened(randf() * 0.2))
		if i < MANY * 0.7:
			var along := randf_range(0.35, 1.6)
			var over := randf_range(-0.42, 0.42)
			leaf.at = _home * Vector3((along + over) * 0.707, 0.004, (along - over) * 0.707)
			leaf.ground = _home.origin.y
			leaf.yaw = randf() * TAU
		else:
			_blow_in(leaf)
			leaf.at.y -= randf() * 1.4
		_show(i)


func _process(delta: float) -> void:
	if _npc == null or _npc.distance_to_player() > NEAR:
		_tip = Vector3.INF
		return
	delta = minf(delta, 0.05)
	var tip := _broom.global_transform * END
	var swing := Vector3.ZERO if _tip == Vector3.INF else (tip - _tip) / maxf(delta, 0.001)
	_tip = tip
	swing.y = 0.0
	var sweeps := tip.y - _home.origin.y < LOW and swing.length() > 0.3
	for i in _leaves.size():
		var leaf := _leaves[i]
		if sweeps and _is_on_porch(leaf.at) and leaf.at.y - _home.origin.y < 0.15 and _flat(leaf.at - tip).length() < REACH:
			leaf.speed += (swing.limit_length(1.4) * 0.16 + _flat(tip + _along * 0.34 - leaf.at) * randf_range(1.2, 2.6) + Vector3.UP * randf_range(0.0, 0.55)) * minf(delta * 11.0, 1.0)
			leaf.turn = randf_range(-9.0, 9.0)
			leaf.still = false
		if leaf.still:
			leaf.rests -= delta
			if leaf.rests < 0.0:
				leaf.size = move_toward(leaf.size, 0.0, delta * 0.8)
				_show(i)
				if leaf.size <= 0.0:
					_blow_in(leaf)
			continue
		_move(leaf, delta)
		_show(i)


func _move(leaf: Leaf, delta: float) -> void:
	var from := leaf.at
	leaf.at += leaf.speed * delta
	var on := _is_on_porch(leaf.at) and leaf.at.y > _home.origin.y - 0.12
	var ground := _home.origin.y if on else leaf.ground
	if not on:
		ground = _ground(leaf.at)
		if ground > leaf.at.y + RISE:
			leaf.at = Vector3(from.x, leaf.at.y, from.z)
			leaf.speed = Vector3(0.0, leaf.speed.y, 0.0)
			ground = leaf.ground
		leaf.ground = ground
	if leaf.at.y > ground + 0.012:
		leaf.speed.y = maxf(leaf.speed.y - 3.4 * delta, -0.62)
		leaf.sway += delta * 4.2
		leaf.speed += Vector3(sin(leaf.sway), 0.0, cos(leaf.sway * 0.8)) * delta * 0.9
		leaf.speed.x *= 1.0 - 1.1 * delta
		leaf.speed.z *= 1.0 - 1.1 * delta
		leaf.tilt = lerpf(leaf.tilt, sin(leaf.sway) * 0.8, delta * 6.0)
		leaf.yaw += leaf.turn * delta
		return
	leaf.at.y = ground + 0.004
	leaf.speed.y = maxf(leaf.speed.y, 0.0)
	leaf.speed.x = move_toward(leaf.speed.x * (1.0 - 3.0 * delta), 0.0, 0.5 * delta)
	leaf.speed.z = move_toward(leaf.speed.z * (1.0 - 3.0 * delta), 0.0, 0.5 * delta)
	leaf.yaw += leaf.turn * delta * minf(leaf.speed.length() * 2.0, 1.0)
	leaf.tilt = lerpf(leaf.tilt, 0.0, delta * 9.0)
	if leaf.speed.length() < 0.02 and absf(leaf.tilt) < 0.02:
		leaf.still = true
		leaf.speed = Vector3.ZERO
		leaf.rests = INF if on else randf_range(RESTS.x, RESTS.y)
		if leaf == _fallen:
			_fallen = null


## In her own frame the edge of the porch runs from her right to ahead of her
func _is_on_porch(at: Vector3) -> bool:
	var spot := _into * at
	return spot.x - spot.z > -1.08 and spot.x + spot.z > -1.8


func _ground(at: Vector3) -> float:
	var hit := _below(at, TREADS)
	if hit.is_empty():
		hit = _below(at, FLOOR)
		if not hit.is_empty() and _is_ramp(hit):
			hit = _below(at, FLOOR, hit.rid)
	return minf(hit.position.y, _home.origin.y - 0.02) if not hit.is_empty() else _home.origin.y - 0.6


func _below(at: Vector3, mask: int, skip := RID()) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 2.0, mask, [_npc.get_rid(), skip]))


func _is_ramp(hit: Dictionary) -> bool:
	var body := hit.collider as CollisionObject3D
	return body != null and (body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as Node).is_in_group(&"stairs")


func _blow_in(leaf: Leaf) -> void:
	leaf.size = randf_range(0.7, 1.15)
	var along := randf_range(0.5, 1.6)
	leaf.at = _home * Vector3(along * 0.707 - 1.1, randf_range(1.15, 1.9), along * 0.707 + 1.1)
	leaf.speed = _home.basis * Vector3(randf_range(0.6, 1.25), 0.0, randf_range(-1.25, -0.6))
	leaf.turn = randf_range(-4.0, 4.0)
	leaf.ground = _home.origin.y
	leaf.still = false
	leaf.rests = INF


## A single leaf falls on the clean boards
func drop_one(at: Vector3) -> void:
	for leaf in _leaves:
		if leaf.still and not _is_on_porch(leaf.at):
			_blow_in(leaf)
			leaf.at = at + Vector3(0.0, 1.25, 0.0) + _home.basis * Vector3(-0.1, 0.0, 0.12)
			leaf.speed = Vector3.ZERO
			_fallen = leaf
			return


func falling_at(otherwise: Vector3) -> Vector3:
	return _fallen.at if _fallen != null else otherwise


func stir(along: Vector3) -> void:
	_along = along


func fling(from: Vector3, way: Vector3) -> void:
	for leaf in _leaves:
		var far := _flat(leaf.at - from).length()
		if far < 0.85 and _is_on_porch(leaf.at) and leaf.at.y - _home.origin.y < 0.3:
			leaf.speed += (way.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * randf_range(1.0, 2.0) + Vector3.UP * randf_range(0.7, 1.7)) * (1.0 - far * 0.35)
			leaf.turn = randf_range(-10.0, 10.0)
			leaf.still = false


func on_porch() -> int:
	return _leaves.filter(func(leaf: Leaf) -> bool: return _is_on_porch(leaf.at) and leaf.at.y - _home.origin.y < 0.1).size()


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


func _show(i: int) -> void:
	var leaf := _leaves[i]
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, leaf.yaw) * Basis(Vector3.RIGHT, leaf.tilt) * Basis.from_scale(Vector3.ONE * maxf(leaf.size, 0.001)), leaf.at))


func _leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for part: Vector2 in [Vector2(-90, 0.3), Vector2(-52, 0.62), Vector2(-30, 0.34), Vector2(2, 0.95), Vector2(24, 0.45), Vector2(52, 0.98), Vector2(70, 0.5), Vector2(90, 1.15)]:
		rim.append(Vector3(cos(deg_to_rad(part.x)) * part.y, 0.0, -sin(deg_to_rad(part.x)) * part.y) * 0.042)
	for flip: float in [1.0, -1.0]:
		for i in rim.size() - 1:
			var fan := [Vector3(0.0, 0.0015, 0.0), rim[i], rim[i + 1]]
			if flip > 0.0:
				fan.reverse()
			for corner: Vector3 in fan:
				var far := absf(corner.x) / SIZE
				tool.set_color(Color.WHITE.darkened(0.22 * (1.0 - clampf(corner.length() / (SIZE * 0.7), 0.0, 1.0))))
				tool.set_normal(Vector3(-0.3 * flip, 1.0, 0.0).normalized())
				tool.add_vertex(Vector3(corner.x * flip, corner.y + 0.014 * far, corner.z))
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.9
	look.emission_enabled = true
	look.emission = Color(0.16, 0.06, 0.02)
	tool.set_material(look)
	return tool.commit()
