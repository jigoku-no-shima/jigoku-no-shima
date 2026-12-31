extends RefCounted

const WaterFx := preload("res://systems/combat/water_fx.gd")
const SLIME := Color(0.46, 0.47, 0.12)
const FEWER := 0.6
const HAZE := 0.2
const HOLDS: Array[StringName] = [&"chest", &"lowerarm.l", &"spine", &"upperleg.r", &"jaw", &"lowerarm.r", &"hips", &"upperleg.l"]
const STRING_LIFE := 1.0
const IRON := Color(0.2, 0.21, 0.24)
const SPARK := Color(1.0, 0.86, 0.55)
const GRAVITY := 9.0
const FEET := 0.3
const KNEE := 1.0
const NUDGE := 0.14
const HOOP := 0.78
const DUST := Color(0.58, 0.57, 0.52)
const STONE := Color(0.44, 0.45, 0.43)
const WOOD := preload("res://assets/paint/kit_wood.tres")

static func slop(parent: Node, at: Vector3, size: float, amount: int) -> void:
	_smooth(WaterFx.splash(parent, at, size, SLIME, ceili(amount * FEWER)))

static func _smooth(of: Node) -> void:
	for part: GPUParticles3D in of.find_children("*", "GPUParticles3D", true, false):
		var drop := part.draw_pass_1 as SphereMesh
		var motion := part.process_material as ParticleProcessMaterial
		if drop == null:
			var fade := (motion.color_ramp as GradientTexture1D).gradient
			var thin := Color(fade.get_color(0), HAZE)
			fade.set_color(0, Color(thin, 0.0))
			fade.add_point(0.15, thin)
			continue
		drop.radius = 0.03
		drop.height = 0.19
		drop.radial_segments = 14
		drop.rings = 7
		drop.material = _see_through()
		motion.particle_flag_align_y = true

static func thud(parent: Node, at: Vector3, radius: float, inner: float, strength: float) -> GroundBurst:
	return GroundBurst.spawn(parent, at, radius, inner, strength).to_stone(DUST, STONE)

static func planks(parent: Node, at: Vector3, push: Vector3, count: int, size: float, look: Color, floor_y: float) -> void:
	var wood: ShaderMaterial = WOOD.duplicate()
	wood.set_shader_parameter(&"tint", look)
	wood.set_shader_parameter(&"foot", 0.0)
	for i in count:
		var plank := MeshInstance3D.new()
		plank.mesh = GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.BOARD, Vector3(0.18, 0.9, 0.06), i % 4)
		plank.material_override = wood
		plank.scale = Vector3(randf_range(0.8, 1.2), randf_range(0.6, 1.3), 1.0) * size
		plank.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(plank)
		var from := at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6)) * size
		plank.global_position = from
		var speed := push * randf_range(0.5, 1.4) + Vector3(randf_range(-2.0, 2.0), randf_range(2.6, 5.2), randf_range(-2.0, 2.0))
		var turn := Vector3(PI / 2.0 + TAU * randi_range(1, 2), randf() * TAU, 0.0)
		var air := (speed.y + sqrt(speed.y * speed.y + 2.0 * GRAVITY * maxf(from.y - floor_y - 0.05, 0.05))) / GRAVITY
		var fly := plank.create_tween()
		fly.tween_method(_fly.bind(plank, from, speed, turn, air), 0.0, air, air)
		var lies := randf_range(1.6, 2.6)
		fly.tween_method(_lie.bind(plank), 0.0, lies, lies)
		fly.tween_property(plank, ^"scale", Vector3.ONE * 0.01, 0.4)
		fly.tween_callback(plank.queue_free)

static func _fly(t: float, plank: Node3D, from: Vector3, speed: Vector3, turn: Vector3, air: float) -> void:
	plank.global_position = from + speed * t + Vector3.DOWN * GRAVITY * t * t / 2.0
	plank.rotation = Vector3(turn.x * t / air, turn.y + t * 2.0, 0.0)

static func _feet_from(piece: Node3D) -> Vector3:
	var player := piece.get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or absf(player.global_position.y - piece.global_position.y) > KNEE:
		return Vector3.INF
	return (player.global_position - piece.global_position) * Vector3(1.0, 0.0, 1.0)

static func _lie(_t: float, plank: Node3D) -> void:
	var feet := _feet_from(plank)
	if feet == Vector3.INF:
		return
	var half := plank.global_basis.y * Vector3(0.45, 0.0, 0.45)
	var off := half * clampf(feet.dot(half) / maxf(half.length_squared(), 0.0001), -1.0, 1.0) - feet
	plank.global_position += off.normalized() * clampf(FEET - off.length(), 0.0, NUDGE)

static func hoop(parent: Node, at: Vector3, way: Vector3, floor_y: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.74
	torus.outer_radius = 0.82
	torus.rings = 40
	torus.ring_segments = 6
	var look := StandardMaterial3D.new()
	look.albedo_color = IRON
	look.roughness = 0.55
	torus.material = look
	ring.mesh = torus
	parent.add_child(ring)
	way = (way * Vector3(1.0, 0.0, 1.0)).normalized()
	ring.global_position = at
	var roll := ring.create_tween()
	roll.tween_method(_roll.bind(ring, at, way, floor_y), 0.0, 1.0, 2.6)
	roll.tween_method(_push_hoop.bind(ring, way), 1.0, 1.0, 0.7)
	roll.tween_property(ring, ^"scale", Vector3.ONE * 0.01, 0.4)
	roll.tween_callback(ring.queue_free)

static func _roll(k: float, ring: Node3D, from: Vector3, way: Vector3, floor_y: float) -> void:
	var t := k * 2.6
	var went := 5.2 * (1.0 - pow(1.0 - k, 2.2))
	var high := 0.82
	var drop := sqrt(2.0 * maxf(from.y - floor_y - high, 0.01) / GRAVITY)
	var up := maxf(from.y - floor_y - GRAVITY * t * t / 2.0, high) if t < drop else high + 0.5 * absf(sin((t - drop) * 5.0)) * exp(-(t - drop) * 3.0)
	var lie := smoothstep(0.72, 1.0, k)
	up = lerpf(up, 0.06, lie)
	ring.global_position = Vector3(from.x, floor_y + up, from.z) + way * went + ring.get_meta(&"aside", Vector3.ZERO)
	var side := way.cross(Vector3.UP)
	var upright := Basis(Quaternion(Vector3.UP, side.lerp(Vector3.UP, lie).normalized()))
	_push_hoop(lie, ring, side)
	ring.global_basis = upright * Basis(Vector3.UP, -went / 0.82 * (1.0 if side.length() > 0.0 else 0.0))

static func _push_hoop(lie: float, ring: Node3D, side: Vector3) -> void:
	var feet := _feet_from(ring)
	if feet == Vector3.INF or feet.length() > HOOP + FEET:
		return
	var way := feet.normalized() if lie > 0.5 else side
	var gap := feet.dot(way) - (HOOP if lie > 0.5 else 0.0)
	if absf(gap) < FEET:
		var push := way * clampf(gap - FEET * (1.0 if gap >= 0.0 else -1.0), -NUDGE, NUDGE)
		ring.set_meta(&"aside", ring.get_meta(&"aside", Vector3.ZERO) + push)
		ring.global_position += push

static func wave(parent: Node, at: Vector3, reach: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 10
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.44, 0.46, 0.13, 0.9)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.15
	torus.material = look
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.05
	ring.scale = Vector3(0.8, 1.6, 0.8)
	var spread := ring.create_tween().set_parallel()
	spread.tween_property(ring, ^"scale", Vector3(reach, 0.5, reach), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	spread.tween_property(look, ^"albedo_color:a", 0.0, 0.45).set_delay(0.45)
	for i in 10:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 10.0)
		spread.tween_callback(slop.bind(parent, at + out * 2.6 + Vector3.UP * 0.1, 0.9, 12)).set_delay(0.12)
	spread.chain().tween_callback(ring.queue_free)

static func iron_sparks(parent: Node, at: Vector3, out: Vector3) -> void:
	var style := SlashStyle.new()
	style.spark_color = SPARK
	style.sparks = 26
	style.dust = 0
	style.flash_size = 1.5
	ImpactEffect.spawn(parent, at + out * 0.06, out, style, 1.0)

static func _see_through() -> StandardMaterial3D:
	var look := slimy()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color.a = 0.7
	return look

static func slimy() -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.albedo_color = SLIME
	look.roughness = 0.2
	look.rim_enabled = true
	look.rim_tint = 0.6
	return look

static func strings(giant: Node3D, skeleton: Skeleton3D) -> void:
	var look := slimy()
	for i in HOLDS.size() * 2:
		var bone := skeleton.find_bone(HOLDS[i % HOLDS.size()])
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / (HOLDS.size() * 2.0) + randf_range(-0.2, 0.2)) * randf_range(0.9, 1.7)
		var strand := MeshInstance3D.new()
		strand.mesh = _strand(randf_range(0.09, 0.16), look)
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		giant.get_parent().add_child(strand)
		var foot := giant.global_position + out + Vector3.UP * 0.1
		var snap := randf_range(0.55, 0.9)
		var pull := strand.create_tween()
		pull.tween_method(_stretch.bind(strand, foot, skeleton, bone, snap), 0.0, 1.0, STRING_LIFE)
		pull.tween_callback(strand.queue_free)

static func _strand(wide: float, look: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(look)
	for ring in 9:
		var k := ring / 8.0
		var thick := wide * (0.28 + 0.72 * pow(absf(k * 2.0 - 1.0), 2.5)) * (1.7 if ring == 0 else 1.0)
		for side in 7:
			var way := Vector3(sin(TAU * side / 6.0), 0.0, cos(TAU * side / 6.0))
			tool.set_normal(way)
			tool.add_vertex(way * thick + Vector3.UP * k)
	for ring in 8:
		for side in 6:
			var at := ring * 7 + side
			for corner: int in [at, at + 7, at + 1, at + 1, at + 7, at + 8]:
				tool.add_index(corner)
	return tool.commit()

static func _stretch(k: float, strand: Node3D, foot: Vector3, skeleton: Skeleton3D, bone: int, snap: float) -> void:
	if not is_instance_valid(skeleton):
		strand.hide()
		return
	var hold := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	var line := hold - foot
	var long := maxf(line.length(), 0.05)
	var after := smoothstep(snap, minf(snap + 0.1, 1.0), k)
	var up := line / long
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var wide := clampf(1.1 / sqrt(long), 0.5, 1.4) * smoothstep(0.0, 0.08, k)
	strand.global_transform = Transform3D(Basis(side * wide, up * long * lerpf(1.0, 0.08, after), side.cross(up) * wide), foot)
