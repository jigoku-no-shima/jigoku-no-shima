extends RefCounted

const FLAME := preload("res://assets/vfx/live_fire/small_fire.gdshader")
const RECORDED := preload("res://assets/vfx/live_fire/torch_far.png")
const BODY := preload("res://characters/enemies/onibi/spirit_body.gdshader")
const Burst := preload("res://characters/enemies/onibi/spirit_burst.gd")
const COLOR := Color(0.15, 0.45, 1.0)
const HOT := Color(0.7, 0.9, 1.0)
const SMOULDER := Color(0.02, 0.07, 0.45)
const BODY_BLUE := Color(0.08, 0.35, 1.0)
const HEART := Color(0.6, 0.9, 1.0)

static func body_material(base: float, tall: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = BODY
	look.set_shader_parameter(&"base", base)
	look.set_shader_parameter(&"tall", tall)
	look.set_shader_parameter(&"seed", randf() * 50.0)
	return look

static func flame_material(width: float, base: float, tall: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = FLAME
	look.set_shader_parameter(&"recorded", RECORDED)
	look.set_shader_parameter(&"smoulder", SMOULDER)
	look.set_shader_parameter(&"body", BODY_BLUE)
	look.set_shader_parameter(&"heart", HEART)
	look.set_shader_parameter(&"width", width)
	look.set_shader_parameter(&"base", base)
	look.set_shader_parameter(&"tall", tall)
	look.set_shader_parameter(&"seed", randf() * 50.0)
	return look

static func flame_box(width: float, base: float, tall: float) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(width * 5.4, (tall * 1.7 - base) * 2.0, width * 5.4)
	return box

static func cards(mesh: Mesh, look: Material, spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = spots.size()
	for i in spots.size():
		copies.set_instance_transform(i, spots[i])
	var card := MultiMeshInstance3D.new()
	card.multimesh = copies
	card.material_override = look
	card.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return card

static func soft_material() -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var dot := GroundBurst._soft_dot() as GradientTexture2D
	dot.gradient.set_offset(1, 0.94)
	look.albedo_texture = dot
	look.disable_fog = true
	return look

static func wisps(count: int, life: float, size: float, area: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = count
	particles.lifetime = life
	particles.local_coords = false
	particles.fixed_fps = 60
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = area
	motion.direction = Vector3.UP
	motion.spread = 40.0
	motion.initial_velocity_min = 0.1
	motion.initial_velocity_max = 0.4
	motion.gravity = Vector3(0.0, 0.5, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.15))
	var shrink_texture := CurveTexture.new()
	shrink_texture.curve = shrink
	motion.scale_curve = shrink_texture
	var fade := Gradient.new()
	fade.set_color(0, Color(HOT, 0.7))
	fade.set_color(1, Color(COLOR, 0.0))
	fade.add_point(0.35, Color(COLOR.lerp(HOT, 0.3), 0.55))
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	motion.color_ramp = fade_texture
	particles.process_material = motion
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * size
	var look := soft_material()
	look.vertex_color_use_as_albedo = true
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.5
	look.distance_fade_max_distance = 1.5
	var glow := (look.albedo_texture as GradientTexture2D).gradient
	glow.add_point(0.25, Color(1.0, 1.0, 1.0, 0.45))
	glow.add_point(0.55, Color(1.0, 1.0, 1.0, 0.1))
	dot.material = look
	particles.draw_pass_1 = dot
	return particles

static func burst(parent: Node, at: Vector3, size: float, seconds: float, energy: float) -> void:
	var flash := Burst.new()
	flash.size = size
	flash.seconds = seconds
	flash.energy = energy
	parent.add_child(flash)
	flash.global_position = at
