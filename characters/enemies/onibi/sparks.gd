class_name Sparks
extends GPUParticles3D

const SIZE := Vector2(0.09, 0.32)

static func burst(parent: Node, at: Vector3, count: int, life: float, start: Color, end: Color, area: Vector3, speed_min: float, speed_max: float, pull: Vector3) -> void:
	var sparks := Sparks.new()
	sparks.amount = count
	sparks.lifetime = life
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.emitting = false
	sparks.local_coords = false
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.visibility_aabb = AABB(Vector3(-4.0, -4.0, -4.0), Vector3(8.0, 8.0, 8.0))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = area
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = speed_min
	motion.initial_velocity_max = speed_max
	motion.gravity = pull
	motion.damping_min = 2.0
	motion.damping_max = 3.0
	motion.scale_min = 0.5
	motion.scale_max = 1.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.4))
	var shrink_texture := CurveTexture.new()
	shrink_texture.curve = shrink
	motion.scale_curve = shrink_texture
	var ramp := Gradient.new()
	ramp.set_color(0, start)
	ramp.set_color(1, end)
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	motion.color_ramp = ramp_texture
	sparks.process_material = motion
	var spark := QuadMesh.new()
	spark.size = SIZE
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = Color(1.8, 1.8, 1.8)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	glow.distance_fade_min_distance = 0.7
	glow.distance_fade_max_distance = 2.0
	glow.albedo_texture = GroundBurst._soft_dot()
	spark.material = glow
	sparks.draw_pass_1 = spark
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sparks.finished.connect(sparks.queue_free)
	sparks.ready.connect(sparks.restart)
	sparks.position = (parent as Node3D).to_local(at) if parent is Node3D else at
	parent.add_child.call_deferred(sparks)
