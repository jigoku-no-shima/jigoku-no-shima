extends Decal

const CRACKS := preload("res://assets/vfx/broken_ground.png")
const RELIEF := preload("res://assets/vfx/broken_ground_normal.png")
const DIRT := preload("res://assets/terrain/dirt.png")
const SLAB_LOOKS: Dictionary[StringName, Texture2D] = {
	&"dirt": DIRT,
	&"grass": DIRT,
	&"dry_grass": DIRT,
	&"forest": DIRT,
	&"stone": preload("res://assets/terrain/stone.png"),
	&"sand": preload("res://assets/terrain/sand.png"),
	&"cave": preload("res://assets/terrain/cave_stone.png"),
}
const SLAB_PATTERN := 0.45
const STONY: Array[StringName] = [&"stone", &"cave"]
const WARM := Color(1.0, 0.84, 0.68)
const BODY_LAYER := 2
const REACH := 0.9
const DEPTH := 0.8
const STAY := 2.4
const FADE := 1.3
const POP := 0.09
const SLABS := 8
const SLAB_MESHES := 4
const FEET := 0.55
const STEEPEST := 0.55

static var _meshes: Array[ArrayMesh] = []


static func spawn(parent: Node3D, at: Vector3, normal: Vector3, radius: float, ground := &"dirt", skip: Array[RID] = [], keep_off: Array[Vector3] = []) -> Decal:
	var broken: Decal = new()
	parent.add_child(broken)
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	broken.global_transform = Transform3D(Basis(side, normal, side.cross(normal)).rotated(normal, randf() * TAU), at)
	broken.modulate = Color.WHITE if ground in STONY else WARM
	broken._crack(radius)
	if SLAB_LOOKS.has(ground):
		broken._lift(radius, slab_look(ground), skip, keep_off)
	return broken


func _crack(radius: float) -> void:
	size = Vector3(radius * 2.0, DEPTH, radius * 2.0) / REACH
	texture_albedo = CRACKS
	texture_normal = RELIEF
	normal_fade = 0.5
	upper_fade = 0.2
	lower_fade = 0.2
	cull_mask &= ~BODY_LAYER
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, ^"modulate:a", 1.0, 0.05)
	tween.tween_property(self, ^"modulate:a", 0.0, FADE).set_delay(STAY).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(queue_free)


func _lift(radius: float, look: Material, skip: Array[RID], keep_off: Array[Vector3]) -> void:
	var space := get_world_3d().direct_space_state
	var turn := randf() * TAU
	for i in SLABS:
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * (i + randf_range(-0.3, 0.3)) / SLABS)
		var spot := global_position + out * radius * randf_range(0.42, 0.7)
		if keep_off.any(func(feet: Vector3) -> bool: return Vector2(feet.x - spot.x, feet.z - spot.z).length() < FEET):
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * DEPTH, spot + Vector3.DOWN * DEPTH, 1, skip))
		if ground.is_empty() or ground.normal.y < STEEPEST:
			continue
		var slab := MeshInstance3D.new()
		slab.mesh = slab_mesh(randi() % SLAB_MESHES)
		slab.material_override = look
		add_child(slab)
		var wide := radius * randf_range(0.24, 0.4)
		var along: Vector3 = out.slide(ground.normal).normalized()
		var across := along.cross(ground.normal)
		var lean := Basis(across, deg_to_rad(randf_range(11.0, 27.0)))
		slab.global_transform = Transform3D(lean * Basis(across, ground.normal, -along).scaled_local(Vector3(wide, wide * 0.6, wide)), ground.position)
		var up := slab.position
		var down: Vector3 = up - global_basis.inverse() * ground.normal * wide * 0.6
		slab.position = down
		var tween := slab.create_tween()
		tween.tween_property(slab, ^"position", up, POP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(slab, ^"position", down, FADE * 0.8).set_delay(STAY + randf() * 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_callback(slab.hide)


static func slab_look(ground: StringName) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = SLAB_LOOKS[ground]
	look.uv1_triplanar = true
	look.uv1_world_triplanar = true
	look.uv1_scale = Vector3.ONE * SLAB_PATTERN
	look.roughness = 1.0
	return look


static func slab_mesh(variant: int) -> ArrayMesh:
	if _meshes.is_empty():
		_meshes.resize(SLAB_MESHES)
	if _meshes[variant] != null:
		return _meshes[variant]
	var chance := RandomNumberGenerator.new()
	chance.seed = 41 + variant * 17
	var corners := 7 + variant % 2
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for i in corners:
		var out := Vector3.FORWARD.rotated(Vector3.UP, -TAU * (i + chance.randf_range(-0.3, 0.3)) / corners) * chance.randf_range(0.42, 0.62)
		top.append(out * Vector3(1.15, 0.0, 0.85) + Vector3.UP * chance.randf_range(0.03, 0.09))
		low.append(out * Vector3(0.95, 0.0, 0.7) - Vector3.UP * chance.randf_range(0.28, 0.4))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var middle := Vector3.UP * 0.07
	for i in corners:
		var next := (i + 1) % corners
		tool.set_color(Color.WHITE * chance.randf_range(1.05, 1.3))
		for point: Vector3 in [middle, top[i], top[next]]:
			tool.add_vertex(point)
		tool.set_color(Color.WHITE * chance.randf_range(0.5, 0.68))
		for point: Vector3 in [top[i], low[i], low[next], top[i], low[next], top[next]]:
			tool.add_vertex(point)
	tool.generate_normals()
	_meshes[variant] = tool.commit()
	return _meshes[variant]
