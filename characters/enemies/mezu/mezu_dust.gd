## A small painted puff under a hoof, as bright as the air of the place and gone in half a second
extends CPUParticles3D

const EARTH := Color(0.74, 0.62, 0.47)
const LASTS := 0.45

static var _look: StandardMaterial3D

static func puff(parent: Node, at: Vector3, size: float, light: float) -> void:
	var dust := new()
	dust._begin(size)
	_look.albedo_color = Color(Color.WHITE * light, 1.0)
	parent.add_child(dust)
	dust.global_position = at + Vector3.UP * 0.05
	dust.restart()

func _begin(size: float) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var spot := QuadMesh.new()
	spot.size = Vector2.ONE * size
	mesh = spot
	material_override = _soft_look()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = MezuBoss.BODY_LAYER
	emitting = false
	one_shot = true
	amount = 7
	lifetime = LASTS
	explosiveness = 1.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = size * 0.4
	anim_offset_max = 1.0
	angle_min = -35.0
	angle_max = 35.0
	direction = Vector3.UP
	spread = 85.0
	flatness = 0.3
	initial_velocity_min = size
	initial_velocity_max = size * 2.6
	damping_min = 1.5
	damping_max = 2.5
	gravity = Vector3.UP * 0.25
	scale_amount_min = 0.7
	scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.0))
	scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.15, 1.0]
	fade.colors = [Color(EARTH, 0.0), Color(EARTH, 0.55), Color(EARTH, 0.0)]
	color_ramp = fade
	finished.connect(queue_free)

static func _soft_look() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_look.vertex_color_use_as_albedo = true
		_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_look.albedo_texture = GroundBurst.Debris.PUFFS
		_look.particles_anim_h_frames = 2
		_look.particles_anim_v_frames = 2
		_look.disable_receive_shadows = true
		_look.proximity_fade_enabled = true
		_look.proximity_fade_distance = 0.12
	return _look
