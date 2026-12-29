extends Node3D

const FRAMES := 3
const MOST_FRAMES := 30
const DEEP := Vector3(0.0, -150.0, 0.0)
const AHEAD := 4.0
const ARENA_VIEW := 45.0
const TINY := 0.0001
const HALF_FADED := 0.5
const WaterFx := preload("res://systems/combat/water_fx.gd")
const BrokenGround := preload("res://systems/combat/broken_ground.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const RootShape := preload("res://characters/enemies/cedar/root_shape.gd")
const RootField := preload("res://characters/enemies/cedar/root_field.gd")
const SHIMMER := preload("res://systems/combat/fire_shimmer.gdshader")
const THORNS := preload("res://assets/forest/thorn_brush_b.glb")
const GiantFx := preload("res://characters/enemies/akaname_giant/giant_fx.gd")
const GiantSpew := preload("res://characters/enemies/akaname_giant/giant_spew.gd")
const SpiritFx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const GozuBurn := preload("res://characters/enemies/gozu/gozu_burn.gd")
const GozuScrape := preload("res://characters/enemies/gozu/gozu_scrape.gd")
const RUBBLE := preload("res://assets/cave/gozu_rubble.glb")
const WOOD := preload("res://assets/paint/kit_wood_dark.tres")
const LACQUER := preload("res://assets/summit/paint/enma_lacquer.tres")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Seal := preload("res://characters/enemies/enma/enma_seal.gd")
const Paper := preload("res://characters/enemies/enma/enma_paper.gd")
const Verdict := preload("res://characters/enemies/enma/enma_verdict.gd")
const Burning := preload("res://characters/enemies/enma/enma_burning.gd")
const Moves := preload("res://characters/enemies/enma/enma_moves.gd")
const WedgeMarker := preload("res://characters/enemies/enma/wedge_marker.gd")
const Needles := preload("res://characters/enemies/enma/enma_needles.gd")
const Lance := preload("res://characters/enemies/enma/enma_lance.gd")
const BlowBurst := preload("res://systems/combat/blow_burst.gd")
const BlowLooks := preload("res://characters/enemies/boss/blow_looks.gd")
const EnmaAsh := preload("res://characters/enemies/enma/enma_ash.gd")

var _kept: Array[Material] = []
var _left := FRAMES
var _unbuilt: Array = []
var _twins: Dictionary[Array, RID] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	position = DEEP
	set_process(false)
	_warm.call_deferred()


func _warm() -> void:
	Save.keep_drawing()
	var bosses := get_parent().find_children("*", "Boss", true, false)
	_paint_marks(bosses)
	var fading := get_parent().find_children("*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool: return mesh.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
	Save.keep_drawing()
	for boss: Boss in bosses:
		Save.keep_drawing()
		_show_hidden(boss, boss)
		if boss.barrier != null:
			_unbuilt.append(boss.barrier)
			_show_fading_near(boss.barrier.global_position, fading)
		if boss is MezuBoss:
			_show_faded(boss)
	Save.keep_drawing()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		_show_hidden(player, player)
		_spawn_steps(player)
	child_entered_tree.connect(_draw_between)
	_spawn_effects(bosses)
	child_entered_tree.disconnect(_draw_between)
	Save.keep_drawing()
	get_tree().call_group(&"warm_up", &"warm_up", self)
	Save.keep_drawing()
	_keep(self)
	for model in _fading_models(bosses):
		add_child(model)
		_show_faded(model)
		Save.keep_drawing()
	_hold_in_view()
	set_process(true)


func _draw_between(_effect: Node) -> void:
	Save.keep_drawing()


func _process(_delta: float) -> void:
	_left -= 1
	_unbuilt = _unbuilt.filter(is_instance_valid)
	for barrier: ArenaBarrier in _unbuilt.duplicate():
		if barrier._wall != null:
			_unbuilt.erase(barrier)
			_show_hidden(barrier)
			_show_faded(barrier)
			_left = FRAMES
	if _left > 0 or (not _unbuilt.is_empty() and _left > -MOST_FRAMES):
		_hold_in_view()
		return
	set_process(false)
	child_entered_tree.connect(func(late: Node) -> void: late.queue_free())
	_clear()


func _exit_tree() -> void:
	_clear()
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))


func _clear() -> void:
	for twin: RID in _twins.values():
		RenderingServer.free_rid(twin)
	_twins.clear()
	for child in get_children():
		child.queue_free()


func _paint_marks(bosses: Array[Node]) -> void:
	var rings: Array[Vector2] = [Vector2(Burning.EDGE, Burning.RIM), Moves.POUND_REACH]
	for boss in bosses:
		if boss is CedarBoss:
			rings.append(Vector2(boss.pulse_inner, boss.pulse_outer))
			rings.append(Vector2(boss.thorns_inner, boss.thorns_outer))
		elif boss is MezuBoss:
			rings.append(Vector2(boss.whirl_inner, boss.whirl_outer))
	for ring in rings:
		RingMarker.ring_texture(ring.x / ring.y)
	WedgeMarker.wedge_texture(Burning.INNER / Burning.EDGE, Burning.HALF_ANGLE)
	for disc: bool in [true, false]:
		DangerMarker.mark_texture(disc)
	DangerMarker.mark_texture(true, true)


func show_hidden(root: Node) -> void:
	_show_hidden(root)


func _show_hidden(root: Node, flashing: Node = null) -> void:
	var white: Material = null
	if flashing != null:
		var flash := flashing.find_children("*", "HitFlashComponent", true, false)
		white = (flash[0] as HitFlashComponent)._white if not flash.is_empty() else null
	for shape: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not shape.is_visible_in_tree():
			_twin(shape, shape.material_override, shape.material_overlay)
		if white != null and shape is MeshInstance3D:
			_twin(shape, shape.material_override, white)


func _show_faded(root: Node) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		_twin(mesh, mesh.material_override, mesh.material_overlay)
		_twin(mesh, mesh.material_override, mesh.material_overlay, HALF_FADED)


func _show_fading_near(place: Vector3, fading: Array[Node]) -> void:
	for mesh: MeshInstance3D in fading:
		if mesh.global_position.distance_to(place) < ARENA_VIEW:
			_twin(mesh, mesh.material_override, mesh.material_overlay, HALF_FADED)


func _hold_in_view() -> void:
	var camera := get_viewport().get_camera_3d()
	var place := global_transform
	if camera != null:
		place = Transform3D(Basis.from_scale(Vector3.ONE * TINY), camera.global_position - camera.global_basis.z * AHEAD)
	for twin: RID in _twins.values():
		RenderingServer.instance_set_transform(twin, place)


func _twin(shape: GeometryInstance3D, look: Material, over: Material, faded: float = 0.0) -> void:
	if not shape.get_base().is_valid():
		return
	var key := [shape.get_base(), look, over, faded]
	if shape is MeshInstance3D:
		for i in shape.get_surface_override_material_count():
			key.append(shape.get_surface_override_material(i))
	if _twins.has(key):
		return
	var twin := RenderingServer.instance_create2(shape.get_base(), get_world_3d().scenario)
	RenderingServer.instance_geometry_set_transparency(twin, faded)
	RenderingServer.instance_geometry_set_cast_shadows_setting(twin, shape.cast_shadow as RenderingServer.ShadowCastingSetting)
	if look != null:
		RenderingServer.instance_geometry_set_material_override(twin, look.get_rid())
	if over != null:
		RenderingServer.instance_geometry_set_material_overlay(twin, over.get_rid())
	if shape is MeshInstance3D:
		for i in shape.get_surface_override_material_count():
			if shape.get_surface_override_material(i) != null:
				RenderingServer.instance_set_surface_override_material(twin, i, shape.get_surface_override_material(i).get_rid())
	_twins[key] = twin


func _spawn_steps(player: Player) -> void:
	for trail: SlashTrail in player.find_children("*", "SlashTrail", true, false):
		var strip := ImmediateMesh.new()
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 3:
			strip.surface_set_color(Color.WHITE)
			strip.surface_set_uv(Vector2.ZERO)
			strip.surface_set_uv2(Vector2.ZERO)
			strip.surface_add_vertex(Vector3.RIGHT * i)
		strip.surface_end()
		_add_shape(strip, trail.material_override)
	for dust: FootDust in player.find_children("*", "FootDust", true, false):
		var puff := GPUParticles3D.new()
		puff.process_material = dust._motion(Color.WHITE, 0.5, Vector3.ZERO, 0.1)
		puff.draw_pass_1 = QuadMesh.new()
		(puff.draw_pass_1 as QuadMesh).material = dust._look
		add_child(puff)


func _fading_models(bosses: Array[Node]) -> Array[Node3D]:
	var models: Array[Node3D] = [THORNS.instantiate()]
	for boss in bosses:
		if boss is EnmaBoss:
			models.append(_shape(RootShape.kind(0), boss.look.ember))
		elif boss is CedarBoss:
			models.append(_shape(RootShape.thorny(0), RootField.thorn_look()))
	return models


func _spawn_effects(bosses: Array[Node]) -> void:
	var here := global_transform
	var at := global_position
	var style := SlashStyle.new()
	style.dust = 4
	ImpactEffect.spawn(self, at, Vector3.FORWARD, style, 1.0)
	var mark := DangerMarker.new()
	add_child(mark)
	mark.show_circle(0.0, 1.0, 9.0, 9.0)
	BrokenGround.spawn(self, at, Vector3.UP, 1.0)
	for variant in BrokenGround.SLAB_MESHES:
		_add_shape(BrokenGround.slab_mesh(variant), BrokenGround.slab_look(&"dirt"))
	ImpactEffect.pierce(self, at, Vector3.FORWARD, style, 1.0)
	GroundBurst.spawn(self, at)
	GroundBurst.spawn(self, at, 2.0, 1.0)
	DeathBurst.spawn(self, at)
	WaterFx.splash(self, at, 1.0, WaterFx.FOUL, 6)
	GiantFx.planks(self, at, Vector3.ZERO, 1, 1.0, Color.WHITE, at.y)
	GiantFx.hoop(self, at, Vector3.FORWARD, at.y)
	GiantFx.wave(self, at, 1.0)
	_add_shape(GiantSpew.Stream.shape(), GiantSpew.Stream.look())
	add_child(WaterFx.spray(WaterFx.FOUL, 4, 0.7, Vector3.UP, 6.0, Vector2.ONE, 0.1))
	_add_shape(GiantFx._strand(0.1, GiantFx.slimy()))
	var slime := SlimeFloor.new(1.0)
	add_child(slime)
	slime.global_position = at
	slime.pour(at, at, 1.0, 9.0)
	LeafBurst.spawn(self, at, 4, Vector3.ONE, Vector2.ONE, 0.5)
	SpiritFx.burst(self, at, 0.5, 9.0, 0.0)
	add_child(GozuBurn.new())
	add_child(GozuScrape.new())
	add_child(RUBBLE.instantiate())
	var splinter := GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER)
	Bits.burst(self, [[splinter, here, WOOD], [splinter, here, LACQUER]], at.y, Vector3.ZERO, 0.0)
	GozuBoss.dust(self, at, 1.0, 0.0, 1.0)
	for variant in GroundBurst.Debris.VARIANTS:
		GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.CLOD, GroundBurst.CLOD_SIZE, variant)
		GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.CHIP, GroundBurst.STONE_SIZE, variant)
	Flames.spawn(self, at, [Vector3.ZERO] as Array[Vector3], Vector2.ONE, 9.0)
	Seal.press(self, here, 1.0, 9.0, 12.0)
	add_child(BlowBurst.veil(Color.BLACK))
	for boss in bosses:
		BlowBurst.spawn(self, at, Vector3.FORWARD, at, BlowLooks.of(boss))
		if boss is EnmaBoss:
			Verdict.spawn(self, boss.look.stamp_mesh(), here, 9.0)
			_show_hidden(Paper.roll_out(self, here, 8.0, Vector2(2.3, 2.2), boss.look.scroll_mesh(), boss.look.things))
			Needles.grow(self, [at] as Array[Vector3], at + Vector3.BACK)
			Lance.strike(self, at + Vector3.BACK, at)
			_burn_to_ash(boss)
		elif boss is MezuBoss:
			_spawn_farewell(boss)
	for kind in RootShape.KINDS:
		RootShape.kind(kind)
		RootShape.thorny(kind)
	var shimmer := ShaderMaterial.new()
	shimmer.shader = SHIMMER
	_add_shape(QuadMesh.new(), shimmer)


func _burn_to_ash(enma: EnmaBoss) -> void:
	for mesh: MeshInstance3D in enma.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		var look := ShaderMaterial.new()
		look.shader = EnmaAsh.LOOK
		_copy_into(self, mesh, look)


func _spawn_farewell(mezu: MezuBoss) -> void:
	var farewell := MezuBoss.Farewell.new()
	for mesh: MeshInstance3D in mezu.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		Save.keep_drawing()
		farewell._make_faint(_copy_into(farewell, mesh, null))
		if mesh.name == &"mezu_body":
			var wrist := MezuBoss.Ending.bare_wrist(mesh, "L")
			farewell.add_child(wrist)
			farewell._make_faint(_copy_into(farewell, wrist, null))
	for size: float in [1.0, 0.05]:
		farewell._drift(1, 1.0, size, Color.WHITE)
	add_child(farewell)


func _copy_into(parent: Node, mesh: MeshInstance3D, look: Material) -> MeshInstance3D:
	var copy: MeshInstance3D = mesh.duplicate()
	for child in copy.get_children():
		child.free()
	copy.show()
	if look != null:
		copy.material_override = look
	parent.add_child(copy)
	return copy


func _add_shape(mesh: Mesh, look: Material = null) -> void:
	add_child(_shape(mesh, look))


func _shape(mesh: Mesh, look: Material) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = look
	return shape


func _keep(root: Node) -> void:
	for shape: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var looks: Array[Material] = [shape.material_override]
		var mesh: Mesh = null
		if shape is GPUParticles3D:
			looks.append(shape.process_material)
			mesh = shape.draw_pass_1
		elif shape is MeshInstance3D:
			mesh = shape.mesh
		for i in (mesh.get_surface_count() if mesh != null else 0):
			looks.append(mesh.surface_get_material(i))
		_kept.append_array(looks.filter(func(look: Material) -> bool: return look != null and not look is ShaderMaterial))
