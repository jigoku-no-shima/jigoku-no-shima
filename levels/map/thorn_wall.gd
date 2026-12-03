## Blocks a path until a mission is done, then breaks apart in a cutscene and disappears with everything under it
extends Node3D

const BUSH_SOUND := preload("res://assets/sfx/world/bushes.wav")
const LEAF := Color(0.36, 0.5, 0.18)
const LEAF_DRY := Color(0.6, 0.52, 0.24)
const SPLINTER := Color(0.52, 0.36, 0.2)
const DUST := Color(0.45, 0.38, 0.28, 0.28)

## Mission that clears this wall when complete
@export var removed_by_mission: StringName = &""
@export var shudder_seconds: float = 0.6
@export var shudder_degrees: float = 7.0
@export var stagger: float = 0.18
@export var fall_seconds: float = 0.8
@export var fall_degrees: float = 80.0
@export var sink: float = 1.6
@export var end_scale: float = 0.15
@export var settle_seconds: float = 1.4

@onready var _shot: Marker3D = $Shot

var _armed := false
var _breaking := false

func _ready() -> void:
	Missions.changed.connect(_check)
	_arm.call_deferred()

func _cleared() -> bool:
	return removed_by_mission != &"" and Missions.is_done(removed_by_mission)

func _arm() -> void:
	if _cleared():
		queue_free()
		return
	_armed = true

func _check() -> void:
	if _breaking or not _cleared():
		return
	if not _armed:
		queue_free()
		return
	_breaking = true
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene == null:
		_break_up()
	else:
		cutscene.play(_shot.global_transform, _break_up)

func _break_up() -> float:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var clumps: Array[Node3D] = []
	for child in get_children():
		var body := child as CollisionObject3D
		if body != null:
			body.collision_layer = 0
			body.collision_mask = 0
			clumps.append(body)
	if clumps.is_empty():
		queue_free()
		return 0.0
	var viewer := _viewer()
	clumps.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(viewer) < b.global_position.distance_squared_to(viewer))
	var center := _center(clumps)
	var away := center - viewer
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -global_basis.z
	var axis := Vector3.UP.cross(away.normalized()).normalized()
	_play_sound(center)
	var tween := create_tween().set_parallel()
	for i in clumps.size():
		var clump := clumps[i]
		var start := clump.global_transform
		var delay := shudder_seconds + stagger * i
		tween.tween_method(_shudder.bind(clump, start, axis, i), 0.0, 1.0, shudder_seconds)
		tween.tween_callback(_burst.bind(clump.global_position)).set_delay(delay)
		tween.tween_method(_tip.bind(clump, start, axis), 0.0, 1.0, fall_seconds).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(_dust.bind(start.origin)).set_delay(delay + fall_seconds * 0.6)
		tween.tween_callback(_thud).set_delay(delay + fall_seconds * 0.7)
	var total := shudder_seconds + stagger * (clumps.size() - 1) + fall_seconds + settle_seconds
	tween.chain().tween_interval(settle_seconds)
	tween.chain().tween_callback(queue_free)
	return total

func _thud() -> void:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene != null:
		cutscene.shake(0.05, 0.4)

func _viewer() -> Vector3:
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		return eye.global_position
	return _shot.global_position

func _center(clumps: Array[Node3D]) -> Vector3:
	var sum := Vector3.ZERO
	for clump in clumps:
		sum += clump.global_position
	return sum / clumps.size()

func _shudder(t: float, clump: Node3D, start: Transform3D, axis: Vector3, index: int) -> void:
	var angle := deg_to_rad(shudder_degrees) * sin(t * TAU * 4.0 + index) * sin(PI * t)
	clump.global_transform = Transform3D(Basis(axis, angle) * start.basis, start.origin)

func _tip(t: float, clump: Node3D, start: Transform3D, axis: Vector3) -> void:
	var turned := Basis(axis, deg_to_rad(fall_degrees) * t) * start.basis
	clump.global_transform = Transform3D(turned * lerpf(1.0, end_scale, t), start.origin + Vector3.DOWN * sink * t)

func _play_sound(at: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = BUSH_SOUND
	sound.bus = &"SFX"
	sound.unit_size = 20.0
	add_child(sound)
	sound.global_position = at
	sound.play()

func _burst(at: Vector3) -> void:
	_spawn(_particles(90, 2.4, LEAF, LEAF_DRY, _leaf_mesh(), Vector3(1.6, 0.8, 1.6), 4.0, Vector3(0.0, -2.0, 0.0), 0.9), at + Vector3.UP * 1.0)
	_spawn(_particles(36, 1.2, SPLINTER, SPLINTER.darkened(0.3), _splinter_mesh(), Vector3(1.2, 0.5, 1.2), 6.0, Vector3(0.0, -9.0, 0.0), 0.95), at + Vector3.UP * 0.6)

func _dust(at: Vector3) -> void:
	_spawn(_particles(12, 2.6, DUST, Color(DUST, 0.0), _dust_mesh(), Vector3(1.8, 0.3, 1.8), 1.0, Vector3(0.0, 0.3, 0.0), 1.0), at + Vector3.UP * 0.3)

func _spawn(particles: GPUParticles3D, at: Vector3) -> void:
	add_child(particles)
	particles.global_position = at
	particles.restart()

func _particles(amount: int, lifetime: float, color: Color, end_color: Color, mesh: Mesh, area: Vector3, speed: float, gravity: Vector3, burst: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = burst
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-8.0, -4.0, -8.0), Vector3(16.0, 10.0, 16.0))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = area
	motion.direction = Vector3.UP
	motion.spread = 70.0
	motion.initial_velocity_min = speed * 0.4
	motion.initial_velocity_max = speed
	motion.gravity = gravity
	motion.damping_min = 0.5
	motion.damping_max = 1.5
	motion.angle_min = -180.0
	motion.angle_max = 180.0
	motion.angular_velocity_min = -240.0
	motion.angular_velocity_max = 240.0
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, end_color)
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	motion.color_ramp = ramp_texture
	particles.process_material = motion
	particles.draw_pass_1 = mesh
	particles.finished.connect(particles.queue_free)
	return particles

func _leaf_mesh() -> Mesh:
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.28, 0.16)
	var material := _particle_material(false)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	leaf.material = material
	return leaf

func _splinter_mesh() -> Mesh:
	var splinter := BoxMesh.new()
	splinter.size = Vector3(0.05, 0.05, 0.4)
	splinter.material = _particle_material(false)
	return splinter

func _dust_mesh() -> Mesh:
	var puff := QuadMesh.new()
	puff.size = Vector2(1.8, 1.8)
	var material := _particle_material(true)
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	soft.gradient = fade
	material.albedo_texture = soft
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 1.5
	puff.material = material
	return puff

func _particle_material(soft: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if soft:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
	return material
