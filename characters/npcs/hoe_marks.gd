extends Node3D

const Debris := preload("res://systems/combat/debris.gd")
const Tilled := preload("res://characters/npcs/tilled_earth.gd")
const BLADE := Vector3(0.0, 0.14, -0.68)
const ROW := Vector2(4.4, 0.8)
const ROW_BEGINS := 1.0
const EARTH := Color(0.24, 0.155, 0.09)
const DUST := Color(0.36, 0.26, 0.17)
const CLOD := Vector3(0.055, 0.042, 0.05)
const NEAR := 30.0
const FLOOR := 1

@export var work: Node

var _hoe: MeshInstance3D
var _row_start: Vector3
var _earth: Tilled
var _clods: GPUParticles3D
var _dust: GPUParticles3D

@onready var _npc: NPC = get_parent()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_hoe = _npc.find_child("hoe", true, false) as MeshInstance3D
	_clods = _burst(20, 0.8, _throw())
	_clods.draw_pass_1 = Debris.pick(Debris.Kind.CLOD, CLOD)
	_clods.material_override = Debris.look(EARTH)
	_dust = _burst(7, 1.1, _drift())
	_dust.draw_pass_1 = _puff()
	work.struck.connect(_strike)
	_row_start = _npc.global_position


func _strike() -> void:
	if _npc.distance_to_player() > NEAR:
		return
	var tip := _hoe.global_transform * BLADE
	var ray := PhysicsRayQueryParameters3D.create(tip + Vector3.UP * 0.5, tip + Vector3.DOWN * 0.5, FLOOR, [_npc.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var up: Vector3 = hit["normal"]
	var back := (_npc.global_position - tip).slide(up).normalized()
	var place := Transform3D(Basis(up.cross(back), up, back).orthonormalized(), hit["position"])
	if _earth == null:
		_lay_row(tip)
	_earth.strike(hit["position"], back)
	for burst: GPUParticles3D in [_clods, _dust]:
		burst.global_transform = place
		burst.reset_physics_interpolation()
		burst.restart()


func _lay_row(tip: Vector3) -> void:
	_earth = Tilled.new()
	_earth.size = ROW
	add_child(_earth)
	var home := Basis(Vector3.UP, _npc.home_yaw)
	var aside := (home.inverse() * (tip - _npc.global_position)).x
	_earth.global_transform = Transform3D(home * Basis(Vector3.UP, PI / 2.0), _row_start + home * Vector3(aside, 0.0, ROW_BEGINS - ROW.x * 0.5))
	_earth.lay([_npc.get_rid()])


func _burst(amount: int, lifetime: float, motion: ParticleProcessMaterial) -> GPUParticles3D:
	var burst := GPUParticles3D.new()
	burst.amount = amount
	burst.lifetime = lifetime
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.local_coords = false
	burst.emitting = false
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
	burst.process_material = motion
	add_child(burst)
	return burst


func _throw() -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.07, 0.01, 0.04)
	motion.direction = Vector3(0.0, 1.0, 0.55)
	motion.spread = 34.0
	motion.initial_velocity_min = 0.9
	motion.initial_velocity_max = 2.1
	motion.gravity = Vector3(0.0, -7.0, 0.0)
	motion.scale_min = 0.35
	motion.scale_max = 1.15
	return motion


func _drift() -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.09, 0.01, 0.07)
	motion.direction = Vector3.UP
	motion.spread = 65.0
	motion.initial_velocity_min = 0.15
	motion.initial_velocity_max = 0.55
	motion.damping_min = 0.6
	motion.damping_max = 1.2
	motion.gravity = Vector3(0.0, 0.08, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	motion.scale_curve = CurveTexture.new()
	motion.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(DUST, 0.0))
	fade.set_color(1, Color(DUST, 0.0))
	fade.add_point(0.1, Color(DUST, 0.22))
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
	look.proximity_fade_distance = 0.12
	Debris.paint_puffs(look, _dust.process_material)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.36
	quad.material = look
	return quad
