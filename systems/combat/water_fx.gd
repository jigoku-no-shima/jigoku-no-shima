extends RefCounted

const FOUL := Color(0.62, 0.66, 0.2)
const CLEAN := Color(0.62, 0.86, 0.93)
const WOOD := Color(0.36, 0.2, 0.1)
const GRAVITY := 9.0
const REST := 1.0
const PUFF := preload("res://assets/vfx/spray_puff.tres")
const DUST := Color(0.6, 0.52, 0.42)


static func splash(parent: Node, at: Vector3, size: float, color: Color, amount: int = 30) -> Node3D:
	var burst := Node3D.new()
	burst.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(burst)
	burst.global_position = at
	for part: GPUParticles3D in [drops(size, color, amount), mist(size, color, maxi(amount / 3, 5))]:
		part.one_shot = true
		part.explosiveness = 0.92
		burst.add_child(part)
		part.restart()
	var life := burst.create_tween()
	life.tween_interval(2.2)
	life.tween_callback(burst.queue_free)
	return burst


static func dust(parent: Node, at: Vector3, size: float) -> void:
	var puff := mist(size, DUST, 7)
	puff.process_mode = Node.PROCESS_MODE_ALWAYS
	puff.one_shot = true
	puff.explosiveness = 0.9
	parent.add_child(puff)
	puff.global_position = at
	puff.finished.connect(puff.queue_free)
	puff.restart()


static func drops(size: float, color: Color, amount: int) -> GPUParticles3D:
	var part := _part(amount, 0.9)
	var motion := _motion(size)
	motion.direction = Vector3.UP
	motion.spread = 55.0
	motion.initial_velocity_min = 2.0 * sqrt(size)
	motion.initial_velocity_max = 5.5 * sqrt(size)
	motion.gravity = Vector3.DOWN * GRAVITY
	motion.scale_min = 0.5 * clampf(size, 0.7, 2.0)
	motion.scale_max = 1.5 * clampf(size, 0.7, 2.0)
	motion.scale_curve = _curve(1.0, 0.0)
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.11
	ball.radial_segments = 6
	ball.rings = 3
	var wet := StandardMaterial3D.new()
	wet.albedo_color = color
	wet.roughness = 0.15
	wet.emission_enabled = true
	wet.emission = color
	wet.emission_energy_multiplier = 0.25
	ball.material = wet
	part.draw_pass_1 = ball
	part.process_material = motion
	return part


static func spray(color: Color, amount: int, life: float, way: Vector3, spread: float, speed: Vector2, wide: float, thick: float = 1.0) -> GPUParticles3D:
	var part := _part(amount, life)
	part.randomness = 0.5
	var motion := _motion(1.0)
	motion.emission_sphere_radius = wide
	motion.particle_flag_align_y = true
	motion.direction = way
	motion.spread = spread
	motion.initial_velocity_min = speed.x
	motion.initial_velocity_max = speed.y
	motion.gravity = Vector3.DOWN * GRAVITY
	motion.scale_min = 0.5 * thick
	motion.scale_max = 1.7 * thick
	motion.scale_curve = _curve(1.0, 0.2)
	var drop := SphereMesh.new()
	drop.radius = 0.022
	drop.height = 0.13
	drop.radial_segments = 5
	drop.rings = 2
	var wet := StandardMaterial3D.new()
	wet.albedo_color = color
	wet.roughness = 0.5
	wet.backlight_enabled = true
	wet.backlight = color * 0.7
	wet.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	wet.distance_fade_min_distance = 0.7
	wet.distance_fade_max_distance = 2.4
	drop.material = wet
	part.draw_pass_1 = drop
	part.process_material = motion
	return part


static func mist(size: float, color: Color, amount: int) -> GPUParticles3D:
	var part := _part(amount, 1.4)
	var motion := _motion(size)
	motion.direction = Vector3.UP
	motion.spread = 80.0
	motion.initial_velocity_min = 0.4 * size
	motion.initial_velocity_max = 1.3 * size
	motion.damping_min = 0.6
	motion.damping_max = 1.2
	motion.gravity = Vector3.UP * 0.25
	motion.scale_min = 0.8 * size
	motion.scale_max = 1.5 * size
	motion.scale_curve = _curve(0.5, 1.3)
	var fade := Gradient.new()
	fade.set_color(0, Color(color.lerp(Color.WHITE, 0.55), 0.42))
	fade.set_color(1, Color(color.lerp(Color.WHITE, 0.55), 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	part.draw_pass_1 = PUFF
	part.process_material = motion
	return part


static func glints(box: Vector3, amount: int, color: Color, size: float) -> GPUParticles3D:
	var part := _part(amount, 1.6)
	var motion := _motion(1.0)
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = box
	motion.direction = Vector3.UP
	motion.spread = 25.0
	motion.initial_velocity_min = 0.3
	motion.initial_velocity_max = 0.9
	motion.gravity = Vector3.ZERO
	motion.scale_min = size * 0.6
	motion.scale_max = size * 1.5
	motion.scale_curve = _curve(1.3, 0.0)
	motion.color = Color(color, 0.95)
	part.visibility_aabb = AABB(-box * 1.5 - Vector3.ONE * 3.0, box * 3.0 + Vector3.ONE * 6.0)
	part.draw_pass_1 = PUFF
	part.one_shot = true
	part.explosiveness = 0.35
	part.process_material = motion
	return part


static func planks(parent: Node, at: Vector3, push: Vector3, count: int, size: float) -> void:
	var look := StandardMaterial3D.new()
	look.albedo_color = WOOD
	look.roughness = 0.9
	for i in count:
		var plank := MeshInstance3D.new()
		var board := BoxMesh.new()
		board.size = Vector3(randf_range(0.5, 1.1), randf_range(0.1, 0.2), 0.06) * size
		board.material = look
		plank.mesh = board
		plank.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(plank)
		var from := at + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.7), randf_range(-0.6, 0.6)) * size
		plank.global_position = from
		plank.rotation = Vector3(randf(), randf(), randf()) * TAU
		var speed := push * randf_range(0.6, 1.3) + Vector3(randf_range(-2.0, 2.0), randf_range(2.6, 5.2), randf_range(-2.0, 2.0))
		var spin := Vector3(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))
		var air := (speed.y + sqrt(speed.y * speed.y + 2.0 * GRAVITY * maxf(from.y - at.y + 0.05, 0.05))) / GRAVITY
		var fly := plank.create_tween()
		fly.tween_method(_fly.bind(plank, from, speed, plank.rotation, spin), 0.0, air, air)
		fly.tween_interval(REST)
		fly.tween_property(plank, ^"scale", Vector3.ONE * 0.01, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.tween_callback(plank.queue_free)


static func _fly(t: float, plank: Node3D, from: Vector3, speed: Vector3, turn: Vector3, spin: Vector3) -> void:
	plank.global_position = from + speed * t + Vector3.DOWN * GRAVITY * t * t / 2.0
	plank.rotation = turn + spin * t


static func _part(amount: int, life: float) -> GPUParticles3D:
	var part := GPUParticles3D.new()
	part.amount = amount
	part.lifetime = life
	part.local_coords = false
	part.emitting = false
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	return part


static func _motion(size: float) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.35 * size
	return motion


static func _curve(from: float, to: float) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 2.0
	curve.add_point(Vector2(0.0, from))
	curve.add_point(Vector2(1.0, to))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
