class_name DeathBurst
extends Node3D

const WISP := preload("res://systems/combat/death_wisp.gdshader")
const PAPER := Color(0.95, 0.93, 0.88)
const FLAKES := 36
const FLAKE_SIZE := Vector3(0.19, 0.012, 0.14)
const FLUTTER_SECONDS := 1.9
const WISP_SECONDS := 1.5
const WISPS: Array[Vector3] = [Vector3(0.05, -0.55, 1.9), Vector3(-0.3, -0.65, 1.25)]

static func spawn(parent: Node, at: Vector3) -> void:
	var burst := DeathBurst.new()
	parent.add_child(burst)
	burst.global_position = at

func _ready() -> void:
	_scatter_flakes()
	for i in WISPS.size():
		_raise_wisp(WISPS[i], -1.0 if i % 2 == 1 else 1.0, i * 0.14)
	create_tween().tween_callback(queue_free).set_delay(FLUTTER_SECONDS + 0.2)

func _scatter_flakes() -> void:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.3
	motion.direction = Vector3.UP
	motion.spread = 130.0
	motion.initial_velocity_min = 2.5
	motion.initial_velocity_max = 7.5
	motion.damping_min = 11.0
	motion.damping_max = 14.0
	var settle := Curve.new()
	settle.add_point(Vector2(0.0, 1.0))
	settle.add_point(Vector2(0.2, 1.0))
	settle.add_point(Vector2(0.3, 0.0))
	settle.add_point(Vector2(1.0, 0.0))
	var settling := CurveTexture.new()
	settling.curve = settle
	motion.damping_curve = settling
	motion.gravity = Vector3(0.0, -1.1, 0.0)
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.9
	motion.turbulence_noise_scale = 2.5
	motion.turbulence_influence_min = 0.04
	motion.turbulence_influence_max = 0.09
	motion.scale_min = 0.45
	motion.scale_max = 1.2
	var flakes := GPUParticles3D.new()
	flakes.amount = FLAKES
	flakes.lifetime = FLUTTER_SECONDS
	flakes.one_shot = true
	flakes.explosiveness = 1.0
	flakes.local_coords = false
	flakes.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	flakes.process_material = motion
	flakes.draw_pass_1 = GroundBurst.Debris.pick(GroundBurst.Debris.Kind.CHIP, FLAKE_SIZE)
	flakes.material_override = GroundBurst.Debris.look(PAPER, 9.0, 0.35)
	flakes.emitting = false
	add_child(flakes)
	flakes.restart()

func _raise_wisp(place: Vector3, side: float, wait: float) -> void:
	var look := ShaderMaterial.new()
	look.shader = WISP
	look.set_shader_parameter(&"age", 0.0)
	look.set_shader_parameter(&"side", side)
	look.set_shader_parameter(&"phase", randf() * TAU)
	var card := QuadMesh.new()
	card.size = Vector2.ONE * place.z
	card.center_offset = Vector3(0.0, place.z / 2.0, 0.0)
	var wisp := MeshInstance3D.new()
	wisp.mesh = card
	wisp.material_override = look
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisp.position = Vector3(place.x, place.y, 0.0)
	add_child(wisp)
	create_tween().tween_property(look, ^"shader_parameter/age", 1.0, WISP_SECONDS).from(0.0).set_delay(wait)
