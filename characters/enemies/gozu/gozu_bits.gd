extends Node3D

const GRAVITY := 15.0
const LIE := 3.2
const SHRINK := 0.7
const BOUNCE := 0.28
const OFF_THE_MARKS := 2
const TIPS := 5.0
const APART := 1.8
const LIE_APART := 3.0
const GONE_BY := 14.0
const SINK := 2.5
const FLAT := 7.0
const UNSEEN := 0.6
const OFF_HERO := 0.98
const WIDE := 0.8
const OFF_WIDE := 0.92
const SETTLED := 1.0
const THIN := 0.2
const BEVEL := 1.2
const HERO_ONLY := 1 << 10
const Spot := preload("res://systems/audio/spot_sound.gd")
const CLATTER := preload("res://assets/sfx/world/hammer_1.wav")
const CAGE_RING := 0.62
const CAGE_OUTLINE: Array[Vector2] = [Vector2(0.62, 0.08), Vector2(0.41, 0.34), Vector2(0.22, 0.55), Vector2(-0.1, 0.51), Vector2(-0.39, 0.47), Vector2(-0.5, 0.36)]

var _pieces: Array[Dictionary] = []
var _age := 0.0
var _floor := 0.0
var _cage: Dictionary
var _apart := false

static var _islands := {}

## The loose parts a mesh is made of, each a mesh of its own round its middle: [mesh, middle]
static func parts_of(mesh: Mesh) -> Array:
	if _islands.has(mesh):
		return _islands[mesh]
	var parts: Array = []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var first := {}
		var root := PackedInt32Array()
		for i in points.size():
			root.append(first.get_or_add(points[i].snappedf(0.0005), i))
		for i in range(0, corners.size(), 3):
			for k: int in [1, 2]:
				root[_root_of(root, corners[i + k])] = _root_of(root, corners[i])
		var groups := {}
		for i in range(0, corners.size(), 3):
			(groups.get_or_add(_root_of(root, corners[i]), []) as Array).append_array([corners[i], corners[i + 1], corners[i + 2]])
		for group: Array in groups.values():
			var box := AABB(points[group[0]], Vector3.ZERO)
			for corner: int in group:
				box = box.expand(points[corner])
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for corner: int in group:
				tool.set_normal(arrays[Mesh.ARRAY_NORMAL][corner])
				tool.add_vertex(points[corner] - box.get_center())
			tool.set_material(mesh.surface_get_material(surface))
			parts.append([tool.commit(), box.get_center()])
	_islands[mesh] = parts
	return parts

static func _root_of(root: PackedInt32Array, at: int) -> int:
	while root[at] != at:
		at = root[at]
	return at

static func burst(parent: Node, meshes: Array, floor_height: float, push: Vector3, strength: float) -> Node3D:
	var bits: Node3D = new()
	bits._floor = floor_height
	parent.add_child(bits)
	for part: Array in meshes:
		var piece := MeshInstance3D.new()
		piece.mesh = part[0]
		if part.size() > 2:
			piece.material_override = part[2]
		piece.layers = OFF_THE_MARKS
		bits.add_child(piece)
		piece.global_transform = part[1]
		var out := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0))
		bits._pieces.append({"cage": part.size() > 3, "landed": false, "node": piece, "size": piece.scale, "speed": push * randf_range(0.6, 1.2) + out * strength, "spin": Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 5.0, "rest": 0.0, "low": minf(piece.mesh.get_aabb().size.x, minf(piece.mesh.get_aabb().size.y, piece.mesh.get_aabb().size.z)) * 0.4})
		if part.size() > 3:
			bits._cage = bits._pieces[-1]
	return bits

## The broken cage gives way and lies there bar by bar
func _fall_apart() -> void:
	_apart = true
	_age = 0.0
	var cage: MeshInstance3D = _cage["node"]
	_pieces.erase(_cage)
	for part: Array in parts_of(cage.mesh):
		var node := MeshInstance3D.new()
		node.mesh = part[0]
		node.layers = OFF_THE_MARKS
		add_child(node)
		node.global_transform = cage.global_transform * Transform3D(Basis.IDENTITY, part[1])
		var out := (node.global_position - cage.to_global(Vector3.DOWN * CAGE_RING)) * Vector3(1.0, 0.0, 1.0)
		_pieces.append({"cage": false, "landed": false, "node": node, "size": Vector3.ONE, "speed": out * randf_range(0.8, 2.2) + Vector3.UP * randf_range(0.0, 0.8), "spin": Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 1.5, "rest": 0.0, "low": 0.0, "wide": minf(node.mesh.get_aabb().size.x, node.mesh.get_aabb().size.z) > WIDE})
	GozuBoss.dust(get_parent(), Vector3(cage.global_position.x, _floor, cage.global_position.z), 0.8, 0.0, 1.2)
	Spot.play_at(get_parent(), CLATTER, cage.global_position, 45.0, -9.0)
	cage.queue_free()

func _make_solid(node: MeshInstance3D) -> void:
	var hero := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if hero == null:
		return
	hero.collision_mask |= HERO_ONLY
	var size := node.mesh.get_aabb().size
	var points := node.mesh.get_faces()
	if size.y < THIN:
		var under := Vector3.DOWN * size.y * 0.5 * signf(node.global_basis.y.y)
		for i in 12:
			points.append(under + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * (size.x * 0.5 + size.y * BEVEL))
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	var body := StaticBody3D.new()
	body.collision_layer = HERO_ONLY
	body.collision_mask = 0
	body.add_to_group(&"wood_floor")
	body.add_child(shape)
	node.add_child(body)

func _lie_flat(node: MeshInstance3D, delta: float) -> void:
	var thin := node.global_basis[node.mesh.get_aabb().get_shortest_axis_index()].normalized()
	var up := Vector3.UP if thin.y >= 0.0 else Vector3.DOWN
	node.global_basis = Basis(Quaternion(thin, thin.slerp(up, 1.0 - exp(-FLAT * delta)).normalized())) * node.global_basis

func _half_height(node: MeshInstance3D) -> float:
	return (node.global_transform * node.mesh.get_aabb()).size.y * 0.5

func _is_seen(node: MeshInstance3D) -> bool:
	var eye := get_viewport().get_camera_3d()
	return eye != null and eye.get_frustum().all(func(side: Plane) -> bool: return side.distance_to(node.global_position) < UNSEEN)

func _clear_up(delta: float) -> void:
	for piece in _pieces.duplicate():
		var node: MeshInstance3D = piece["node"]
		if _age > GONE_BY:
			node.global_position.y -= _half_height(node) * 2.2 * delta / SINK
		if _age > GONE_BY + SINK or not _is_seen(node):
			_pieces.erase(piece)
			node.queue_free()
	if _pieces.is_empty():
		queue_free()

func _process(delta: float) -> void:
	_age += delta
	if not _cage.is_empty() and not _apart and _age > APART:
		_fall_apart()
	if _apart and _age > LIE_APART:
		_clear_up(delta)
		return
	if _age > LIE + SHRINK:
		queue_free()
		return
	for piece in _pieces:
		var node: MeshInstance3D = piece["node"]
		if _age > LIE:
			var left := maxf(1.0 - (_age - LIE) / SHRINK, 0.01)
			node.scale = piece["size"] * left
			node.global_position.y = _floor + (piece["rest"] as float) * left
			continue
		var speed: Vector3 = piece["speed"]
		speed.y -= GRAVITY * delta
		node.global_position += speed * delta
		var turn: Vector3 = piece["spin"]
		if turn.length() > 0.05:
			node.global_basis = Basis(turn.normalized(), turn.length() * delta) * node.global_basis
		if piece["cage"] and piece["landed"]:
			_tip_over(node, delta)
		if piece["cage"]:
			_keep_off_hero(node, node.to_global(Vector3.DOWN * CAGE_RING), OFF_HERO)
		elif piece.get("wide", false):
			if _age > SETTLED:
				piece["wide"] = false
				_make_solid(node)
			else:
				_keep_off_hero(node, node.global_position, OFF_WIDE)
		if _apart and piece["landed"]:
			_lie_flat(node, delta)
		var low: float = _floor + (_cage_low(node) if piece["cage"] else _half_height(node) if _apart else piece["low"])
		if node.global_position.y < low and speed.y < 0.0:
			node.global_position.y = low
			piece["landed"] = true
			if piece["cage"] or _apart:
				turn = Vector3.ZERO
			speed = Vector3(speed.x * 0.45, -speed.y * BOUNCE if speed.y < -1.5 else 0.0, speed.z * 0.45)
			piece["spin"] = turn * 0.35
		piece["speed"] = speed
		piece["rest"] = node.global_position.y - _floor

func _tip_over(cage: MeshInstance3D, delta: float) -> void:
	var up := cage.global_basis.y.normalized()
	var eye := get_viewport().get_camera_3d()
	var flat := (up * Vector3(1.0, 0.0, 1.0)).normalized() if absf(up.y) < 0.99 else cage.global_basis.x.normalized()
	if eye != null:
		var across := (eye.global_position - cage.global_position).cross(Vector3.UP).normalized()
		flat = across if across.dot(cage.global_basis.y) >= 0.0 else -across
	cage.global_basis = Basis(Quaternion(up, up.slerp(flat, 1.0 - exp(-TIPS * delta)).normalized())) * cage.global_basis

func _keep_off_hero(node: MeshInstance3D, middle: Vector3, room: float) -> void:
	var hero := get_tree().get_first_node_in_group(&"player") as Node3D
	if hero == null:
		return
	var off := middle - hero.global_position
	var flat := Vector3(off.x, 0.0, off.z)
	if flat.length() < room and flat.length() > 0.01 and off.y < 1.8:
		node.global_position += flat.normalized() * (room - flat.length())

func _cage_low(cage: MeshInstance3D) -> float:
	var up := cage.global_basis.y.normalized().y
	var wide := sqrt(maxf(1.0 - up * up, 0.0))
	var most := 0.0
	for edge in CAGE_OUTLINE:
		most = maxf(most, edge.y * wide - edge.x * up)
	return most + CAGE_RING * up
