extends RefCounted

const HOT := Color(1.0, 0.6, 0.2)
const EMBER := Color(1.0, 0.32, 0.05)


static func make(amount: int, seconds: float, size: float, speed: Vector2, reach: float, spread := 60.0, gravity := -6.0) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = reach
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = speed.x
	motion.initial_velocity_max = speed.y
	motion.gravity = Vector3(0.0, gravity, 0.0)
	motion.damping_min = 0.5
	motion.damping_max = 1.5
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.7
	motion.turbulence_noise_scale = 3.0
	motion.scale_min = 0.35
	motion.scale_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	fade.colors = PackedColorArray([HOT, HOT, EMBER, Color(EMBER, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(1.4, 1.4, 1.4)
	look.albedo_texture = GroundBurst._soft_dot()
	look.disable_fog = true
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * size
	dot.material = look
	var sparks := GPUParticles3D.new()
	sparks.process_material = motion
	sparks.draw_pass_1 = dot
	sparks.amount = amount
	sparks.lifetime = seconds
	sparks.local_coords = false
	sparks.emitting = false
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.visibility_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	return sparks


static func burst(parent: Node, at: Vector3, amount: int, speed := Vector2(2.0, 7.0), reach := 0.4, seconds := 0.9) -> void:
	var sparks := make(roundi(amount * 1.5), seconds, 0.085, speed, reach)
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	parent.add_child(sparks)
	sparks.global_position = at
	sparks.finished.connect(sparks.queue_free)
	sparks.restart()
