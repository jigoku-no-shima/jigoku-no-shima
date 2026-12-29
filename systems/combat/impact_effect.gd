class_name ImpactEffect
extends Node3D

const FLASH := preload("res://systems/combat/impact_flash.gdshader")
const RING := preload("res://systems/combat/thrust_ring.gdshader")
const FLASH_SECONDS := 0.16
const RING_SECONDS := 0.22
const SPARK_SECONDS := 0.35
const DUST_SECONDS := 0.6
const DUST_COLOR := Color(0.72, 0.66, 0.56)

static func spawn(parent: Node, at: Vector3, along: Vector3, style: SlashStyle, weight: float) -> ImpactEffect:
	var effect := ImpactEffect.new()
	parent.add_child(effect)
	effect.global_position = at
	effect._add_flash(along, style, weight)
	if style.sparks > 0:
		effect._add_sparks(along, style, weight)
	if style.dust > 0:
		effect._add_dust(style, weight)
	effect.create_tween().tween_callback(effect.queue_free).set_delay(1.0)
	return effect

static func pierce(parent: Node, at: Vector3, along: Vector3, style: SlashStyle, weight: float) -> ImpactEffect:
	var effect := ImpactEffect.new()
	parent.add_child(effect)
	effect.look_at_from_position(at, at + along)
	var quad := effect._add_quad(RING, style.ring * weight, RING_SECONDS, style.body_color)
	var look := quad.material_override as ShaderMaterial
	look.set_shader_parameter(&"core", style.core_color)
	look.set_shader_parameter(&"glow", style.glow)
	effect.create_tween().tween_property(effect, "global_position", at + along * 0.35, RING_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	effect.create_tween().tween_callback(effect.queue_free).set_delay(RING_SECONDS)
	return effect

func _add_quad(shader: Shader, size: float, seconds: float, color: Color) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = Vector2.ONE * size
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"tint", color)
	look.set_shader_parameter(&"seed", randi() % 1000)
	look.set_shader_parameter(&"age", 0.0)
	quad.material_override = look
	add_child(quad)
	create_tween().tween_property(look, "shader_parameter/age", 1.0, seconds)
	return quad

func _add_flash(along: Vector3, style: SlashStyle, weight: float) -> void:
	var quad := _add_quad(FLASH, style.flash_size * weight, FLASH_SECONDS, style.spark_color)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var out := (camera.global_position - global_position).normalized()
	var across := along - out * along.dot(out)
	if across.length_squared() < 0.001:
		across = camera.global_basis.x
	across = across.normalized()
	quad.global_basis = Basis(across, out.cross(across), out)
	quad.global_position += out * 0.25

func _particles(amount: int, seconds: float, motion: ParticleProcessMaterial, size: Vector2, billboard: BaseMaterial3D.BillboardMode) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = seconds
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.local_coords = false
	particles.process_material = motion
	particles.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = GroundBurst._soft_dot()
	look.billboard_mode = billboard
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.25
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.4
	look.distance_fade_max_distance = 1.4
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = look
	particles.draw_pass_1 = quad
	add_child(particles)
	particles.restart()
	return particles

func _fade(from: Color, middle: float) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = [0.0, middle, 1.0]
	gradient.colors = [from, from, Color(from, 0.0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	return ramp

func _add_sparks(along: Vector3, style: SlashStyle, weight: float) -> void:
	var motion := ParticleProcessMaterial.new()
	motion.direction = (along + Vector3.UP * 0.35).normalized()
	motion.spread = 42.0
	motion.initial_velocity_min = 2.5 * weight
	motion.initial_velocity_max = 7.0 * weight
	motion.damping_min = 6.0
	motion.damping_max = 10.0
	motion.gravity = Vector3(0.0, -9.0, 0.0)
	motion.scale_min = 0.5
	motion.scale_max = 1.3
	motion.color_ramp = _fade(style.spark_color, 0.5)
	var sparks := _particles(ceili(style.sparks * weight), SPARK_SECONDS, motion, Vector2(0.045, 0.36), BaseMaterial3D.BILLBOARD_DISABLED)
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY

func _add_dust(style: SlashStyle, weight: float) -> void:
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = 0.8 * weight
	motion.initial_velocity_max = 2.2 * weight
	motion.damping_min = 3.0
	motion.damping_max = 4.0
	motion.gravity = Vector3(0.0, 0.4, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	motion.color_ramp = _fade(Color(DUST_COLOR, 0.5), 0.15)
	var dust := _particles(ceili(style.dust * weight), DUST_SECONDS, motion, Vector2.ONE * 0.5, BaseMaterial3D.BILLBOARD_PARTICLES)
	GroundBurst.Debris.paint_puffs(dust.draw_pass_1.surface_get_material(0), motion)
