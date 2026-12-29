extends RefCounted

const CLOD := preload("res://assets/secrets/clod.glb")
const EARTH := Color(0.46, 0.35, 0.24)
const STONE := Color(0.56, 0.54, 0.5)
const WOOD := Color(0.6, 0.45, 0.28)

static func puff(parent: Node, at: Vector3, wide: float, strength: float, color := EARTH, thick := 0.3) -> void:
	_emit(parent, at, _dust(wide, strength, color, thick))
	_emit(parent, at, _crumbs(wide, strength, color))


static func _emit(parent: Node, at: Vector3, particles: GPUParticles3D) -> void:
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = false
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles)
	particles.global_position = at
	particles.restart()


static func _motion(wide: float) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(wide, 0.03, wide)
	motion.direction = Vector3.UP
	return motion


static func _dust(wide: float, strength: float, color: Color, thick: float) -> GPUParticles3D:
	var dust := GPUParticles3D.new()
	dust.amount = maxi(int(9.0 * strength), 4)
	dust.lifetime = 0.55 + 0.4 * strength
	var motion := _motion(wide)
	motion.spread = 70.0
	motion.initial_velocity_min = 0.5 * strength
	motion.initial_velocity_max = 1.7 * strength
	motion.damping_min = 1.6
	motion.damping_max = 2.6
	motion.gravity = Vector3(0.0, -0.15, 0.0)
	motion.scale_min = 0.5
	motion.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var growing := CurveTexture.new()
	growing.curve = grow
	motion.scale_curve = growing
	var fade := Gradient.new()
	fade.set_color(0, Color(color, thick))
	fade.set_color(1, Color(color, 0.0))
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	motion.color_ramp = fading
	dust.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (0.3 + 0.35 * strength)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	GroundBurst.Debris.paint_puffs(look, motion)
	look.disable_receive_shadows = true
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.25
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.4
	look.distance_fade_max_distance = 1.2
	quad.material = look
	dust.draw_pass_1 = quad
	return dust


static func _crumbs(wide: float, strength: float, color: Color) -> GPUParticles3D:
	var crumbs := GPUParticles3D.new()
	crumbs.amount = maxi(int(16.0 * strength), 6)
	crumbs.lifetime = 0.75
	var motion := _motion(wide)
	motion.spread = 42.0
	motion.initial_velocity_min = 1.2 + strength
	motion.initial_velocity_max = 2.4 + 2.2 * strength
	motion.gravity = Vector3(0.0, -11.0, 0.0)
	motion.scale_min = 0.35
	motion.scale_max = 1.3
	crumbs.process_material = motion
	crumbs.draw_pass_1 = GroundBurst.Debris.pick(GroundBurst.Debris.Kind.CLOD, Vector3(0.075, 0.055, 0.065))
	crumbs.material_override = GroundBurst.Debris.look(color.darkened(0.35))
	return crumbs


static func fling(parent: Node, from: Vector3, to: Vector3, seconds: float, size: float, bend := Vector3.ZERO) -> void:
	var clod := CLOD.instantiate() as Node3D
	clod.top_level = true
	parent.add_child(clod)
	var spin := Vector3(randf_range(-11.0, 11.0), randf_range(-6.0, 6.0), randf_range(-11.0, 11.0))
	var push := (to - from) / seconds + Vector3.UP * 4.9 * seconds
	var fly := func(time: float) -> void:
		clod.global_position = from + push * time + Vector3.DOWN * 4.9 * time * time + bend * sin(time / seconds * PI)
		clod.rotation = spin * time
		clod.scale = Vector3.ONE * size
	fly.call(0.0)
	var tween := clod.create_tween()
	tween.tween_method(fly, 0.0, seconds, seconds)
	tween.tween_property(clod, ^"scale", Vector3.ONE * 0.02, 0.5).set_delay(0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(clod.queue_free)
