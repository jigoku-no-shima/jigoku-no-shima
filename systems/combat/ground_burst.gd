## One-shot burst of dust and flying bits of earth where something slams the ground.
## Spawn with GroundBurst.spawn(); it frees itself once the last bit lands.
## radius spreads the burst over a disc (or a ring when inner_radius is set, for shockwaves).
class_name GroundBurst
extends Node3D

const Debris := preload("res://systems/combat/debris.gd")
const DUST_COLOR := Color(0.55, 0.47, 0.37)
const EARTH_COLOR := Color(0.3, 0.21, 0.13)
const DUST_LIFETIME := 1.4
const PUFF_LIFT := 0.32
const THINS_AT := 0.55
const THIN := 0.1
const EARTH_LIFETIME := 1.1
const STONE_SIZE := Vector3(0.28, 0.17, 0.23)
const CLOD_SIZE := Vector3(0.24, 0.19, 0.22)

var radius: float = 0.6
var inner_radius: float = 0.0
## Scales how many particles and how hard they fly
var strength: float = 1.0

var _running: int = 0

static func spawn(parent: Node, at: Vector3, burst_radius: float = 0.6, burst_inner_radius: float = 0.0, burst_strength: float = 1.0) -> GroundBurst:
	var burst := GroundBurst.new()
	burst.radius = burst_radius
	burst.inner_radius = burst_inner_radius
	burst.strength = burst_strength
	parent.add_child(burst)
	burst.global_position = at
	return burst

func to_stone(dust_color: Color, stone_color: Color) -> GroundBurst:
	((get_child(0) as GPUParticles3D).draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = dust_color
	var stones := get_child(1) as GPUParticles3D
	stones.draw_pass_1 = Debris.pick(Debris.Kind.CHIP, STONE_SIZE)
	stones.material_override = Debris.look(stone_color)
	return self

func thin_out(seconds: float) -> GroundBurst:
	var dust := get_child(0) as GPUParticles3D
	dust.lifetime = seconds
	var fade := ((dust.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient
	fade.add_point(THINS_AT, Color(DUST_COLOR, THIN))
	return self

func _ready() -> void:
	_emit(_make_dust())
	_emit(_make_earth())

func _emit(particles: GPUParticles3D) -> void:
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.local_coords = false
	var reach := radius + 5.0 * maxf(strength, 1.0)
	particles.visibility_aabb = AABB(Vector3(-reach, -4.0, -reach), Vector3(reach * 2.0, reach * 2.0, reach * 2.0))
	particles.emitting = false
	particles.finished.connect(_on_finished)
	add_child(particles)
	_running += 1
	particles.restart()

func _on_finished() -> void:
	_running -= 1
	if _running <= 0:
		queue_free()

func _shape(motion: ParticleProcessMaterial) -> void:
	if inner_radius > 0.0:
		motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		motion.emission_ring_axis = Vector3.UP
		motion.emission_ring_radius = radius
		motion.emission_ring_inner_radius = inner_radius
		motion.emission_ring_height = 0.1
	else:
		motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		motion.emission_box_extents = Vector3(radius, 0.05, radius)

func _make_dust() -> GPUParticles3D:
	var dust := GPUParticles3D.new()
	var wide := clampf(sqrt(radius), 1.0, 2.2)
	dust.amount = maxi(int(14 * strength * maxf(radius, 1.0) / wide), 6)
	dust.lifetime = DUST_LIFETIME
	var motion := ParticleProcessMaterial.new()
	_shape(motion)
	motion.emission_shape_offset = Vector3.UP * PUFF_LIFT * wide
	motion.direction = Vector3.UP
	motion.spread = 60.0
	motion.initial_velocity_min = 0.6 * strength
	motion.initial_velocity_max = 1.8 * strength
	motion.damping_min = 1.5
	motion.damping_max = 2.5
	motion.gravity = Vector3(0.0, 0.3, 0.0)
	motion.scale_min = 0.8
	motion.scale_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	motion.scale_curve = grow_texture
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.09, 1.0]
	fade.colors = [Color(DUST_COLOR, 0.0), Color(DUST_COLOR, 0.55), Color(DUST_COLOR, 0.0)]
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	motion.color_ramp = fade_texture
	dust.process_material = motion

	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 0.9 * wide
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	Debris.paint_puffs(look, motion)
	look.disable_receive_shadows = true
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.18
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.6
	look.distance_fade_max_distance = 2.0
	puff.material = look
	dust.draw_pass_1 = puff
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dust

func _make_earth() -> GPUParticles3D:
	var earth := GPUParticles3D.new()
	earth.amount = maxi(int(10 * strength * maxf(radius, 1.0)), 5)
	earth.lifetime = EARTH_LIFETIME
	var motion := ParticleProcessMaterial.new()
	_shape(motion)
	motion.direction = Vector3.UP
	motion.spread = 35.0
	motion.initial_velocity_min = 3.0 * strength
	motion.initial_velocity_max = 6.0 * strength
	motion.gravity = Vector3(0.0, -14.0, 0.0)
	motion.scale_min = 0.25
	motion.scale_max = 1.2 * clampf(sqrt(radius), 1.0, 1.7)
	earth.process_material = motion
	earth.draw_pass_1 = Debris.pick(Debris.Kind.CLOD, CLOD_SIZE)
	earth.material_override = Debris.look(EARTH_COLOR)
	return earth

static func _soft_dot() -> Texture2D:
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	texture.gradient = gradient
	return texture
