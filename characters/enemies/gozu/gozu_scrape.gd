extends Node3D

const Debris := preload("res://systems/combat/debris.gd")
const SPARK := Color(1.0, 0.62, 0.24)

var _dust: GPUParticles3D
var _sparks: GPUParticles3D

func _init() -> void:
	top_level = true
	_dust = _emitter(26, 1.1)
	var rise: ParticleProcessMaterial = _dust.process_material
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rise.emission_box_extents = Vector3(0.35, 0.03, 0.35)
	rise.initial_velocity_min = 0.3
	rise.initial_velocity_max = 1.0
	rise.damping_min = 0.8
	rise.damping_max = 1.4
	rise.gravity = Vector3(0.0, 0.35, 0.0)
	rise.scale_min = 0.5
	rise.scale_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var grown := CurveTexture.new()
	grown.curve = grow
	rise.scale_curve = grown
	rise.color_ramp = _fading(0.3)
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 0.95
	var look := _look(GozuBoss.DUST_TINT * 0.8)
	Debris.paint_puffs(look, rise)
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.35
	puff.material = look
	_dust.draw_pass_1 = puff
	_sparks = _emitter(34, 0.42)
	var fly: ParticleProcessMaterial = _sparks.process_material
	fly.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fly.emission_sphere_radius = 0.12
	fly.spread = 38.0
	fly.initial_velocity_min = 1.6
	fly.initial_velocity_max = 4.6
	fly.gravity = Vector3(0.0, -9.0, 0.0)
	fly.particle_flag_align_y = true
	fly.scale_min = 0.5
	fly.scale_max = 1.1
	fly.color_ramp = _fading(1.0)
	var streak := QuadMesh.new()
	streak.size = Vector2(0.022, 0.2)
	var hot := _look(SPARK * 1.6)
	hot.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	hot.billboard_keep_scale = true
	hot.albedo_texture = GroundBurst._soft_dot()
	hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	streak.material = hot
	_sparks.draw_pass_1 = streak

func _emitter(amount: int, life: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.local_coords = false
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-16.0, -4.0, -16.0), Vector3(32.0, 12.0, 32.0))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = ParticleProcessMaterial.new()
	(particles.process_material as ParticleProcessMaterial).direction = Vector3.UP
	add_child(particles)
	return particles

func _fading(strongest: float) -> GradientTexture1D:
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, strongest))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture1D.new()
	texture.gradient = fade
	return texture

func _look(color: Color) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = color
	look.disable_receive_shadows = true
	return look

func rub(at: Vector3, moving: Vector3) -> void:
	global_position = at
	var speed := moving.length()
	var share := clampf((speed - 0.5) / 3.5, 0.0, 1.0)
	_dust.emitting = share > 0.0
	_sparks.emitting = share > 0.15
	if share <= 0.0:
		return
	_dust.amount_ratio = lerpf(0.35, 1.0, share)
	_sparks.amount_ratio = lerpf(0.2, 1.0, share * share)
	(_sparks.process_material as ParticleProcessMaterial).direction = (-moving / speed + Vector3.UP * 0.55).normalized()

func rest() -> void:
	_dust.emitting = false
	_sparks.emitting = false
