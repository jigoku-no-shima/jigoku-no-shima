class_name FootDust
extends Node

const DIRT := Color(0.47, 0.37, 0.25)
const STONE := Color(0.56, 0.54, 0.5)
const WOOD := Color(0.55, 0.46, 0.34)
const ASH := Color(0.3, 0.28, 0.31)
const HEIGHT := 0.07

@export var player: Player

var _look: StandardMaterial3D
var _grow := CurveTexture.new()


func _ready() -> void:
	_look = StandardMaterial3D.new()
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_look.vertex_color_use_as_albedo = true
	_look.albedo_texture = GroundBurst._soft_dot()
	_look.disable_receive_shadows = true
	_look.proximity_fade_enabled = true
	_look.proximity_fade_distance = 0.12
	_look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_look.distance_fade_min_distance = 0.3
	_look.distance_fade_max_distance = 1.0
	_grow.curve = Curve.new()
	_grow.curve.add_point(Vector2(0.0, 0.45))
	_grow.curve.add_point(Vector2(1.0, 1.0))


func foot(side: String) -> Vector3:
	var skeleton := player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var spot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("foot." + side)).origin
	return Vector3(spot.x, player.global_position.y, spot.z)


## A few soft puffs low over the ground, in its colour. way is where they drift
func puff(at: Vector3, count: int, size: float, thick: float, way := Vector3.ZERO, spread := 0.06) -> void:
	if player._is_wading():
		return
	var dust := GPUParticles3D.new()
	dust.amount = count
	dust.lifetime = 0.5
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.local_coords = false
	dust.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, 2.0, 3.0))
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.process_material = _motion(_ground(), thick, way, spread)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _look
	dust.draw_pass_1 = quad
	dust.emitting = false
	dust.finished.connect(dust.queue_free)
	player.get_parent().add_child(dust)
	dust.global_position = at + Vector3.UP * HEIGHT
	dust.restart()


## Loose ash that a step throws up, low clouds first and a few flakes higher
func puff_ash() -> void:
	puff(player.global_position, 12, 0.36, 0.34, Vector3.ZERO, 0.26)
	puff(player.global_position + Vector3.UP * 0.12, 9, 0.05, 0.85, Vector3.UP * 0.9, 0.24)


func _motion(color: Color, thick: float, way: Vector3, spread: float) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(spread, 0.015, spread)
	motion.direction = (way + Vector3.UP * 0.45).normalized()
	motion.spread = 40.0
	motion.flatness = 0.3
	motion.initial_velocity_min = 0.25
	motion.initial_velocity_max = 0.8
	motion.damping_min = 1.2
	motion.damping_max = 2.0
	motion.gravity = Vector3(0.0, 0.15, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	motion.scale_curve = _grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, thick))
	fade.set_color(1, Color(color, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return motion


func _ground() -> Color:
	match player._ground():
		&"wood":
			return WOOD
		&"stone":
			return STONE
		&"ash":
			return ASH
	return DIRT
