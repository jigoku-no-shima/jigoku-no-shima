## Soft dust where the end of a broom brushes the ground
extends GPUParticles3D

const Debris := preload("res://systems/combat/debris.gd")
const EARTH := Color(0.5, 0.43, 0.33)
const LOW := 0.07
const FAST := 0.35
const SIZE := 0.26
const THICK := 0.22
const FLOOR := 1
const END := Vector3(0.0, 0.0, -0.635)
const DRAG := 0.05
const MOST_DRAG := 0.1
const EASE := 14.0

@export var broom_name: String = "broom"
@export var work: Node

var _broom: MeshInstance3D
var _bristles: ShaderMaterial
var _drag := Vector3.ZERO
var _last := Vector3.INF

@onready var _npc: NPC = get_parent()


func _ready() -> void:
	process_priority = 10
	_broom = _npc.find_child(broom_name, true, false) as MeshInstance3D
	var straws := _broom.get_node(^"bristles") as MeshInstance3D
	_bristles = straws.mesh.surface_get_material(0).duplicate()
	straws.material_override = _bristles
	process_material = _motion()
	draw_pass_1 = _puff()


func is_sweeping() -> bool:
	return emitting


func _process(delta: float) -> void:
	var tip := _broom.global_transform * END
	var speed := 0.0 if _last == Vector3.INF else tip.distance_to(_last) / maxf(delta, 0.001)
	var ground := _ground(tip)
	_bend(Vector3.ZERO if _last == Vector3.INF else (_last - tip) / maxf(delta, 0.001), ground, delta)
	_last = tip
	emitting = work.is_working() and speed > FAST and tip.y - ground < LOW
	if emitting:
		global_position = tip


func _bend(behind: Vector3, ground: float, delta: float) -> void:
	_drag = _drag.lerp((behind * DRAG).limit_length(MOST_DRAG), 1.0 - exp(-EASE * delta))
	_bristles.set_shader_parameter(&"drag", _drag)
	_bristles.set_shader_parameter(&"ground", ground)


func _ground(tip: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(tip + Vector3.UP * 0.4, tip + Vector3.DOWN * 0.4, FLOOR, [_npc.get_rid()])
	var hit := _npc.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else -INF


func _motion() -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.06, 0.01, 0.06)
	motion.direction = Vector3.UP
	motion.spread = 60.0
	motion.inherit_velocity_ratio = 0.35
	motion.initial_velocity_min = 0.08
	motion.initial_velocity_max = 0.3
	motion.damping_min = 0.5
	motion.damping_max = 1.0
	motion.gravity = Vector3(0.0, 0.06, 0.0)
	motion.scale_min = 0.5
	motion.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	motion.scale_curve = CurveTexture.new()
	motion.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(EARTH, 0.0))
	fade.set_color(1, Color(EARTH, 0.0))
	fade.add_point(0.15, Color(EARTH, THICK))
	motion.color_ramp = GradientTexture1D.new()
	motion.color_ramp.gradient = fade
	return motion


func _puff() -> QuadMesh:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.disable_receive_shadows = true
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.1
	Debris.paint_puffs(look, process_material)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SIZE
	quad.material = look
	return quad
