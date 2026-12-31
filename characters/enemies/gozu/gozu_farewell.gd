extends "res://characters/enemies/boss/boss_farewell.gd"

const Flame := preload("res://characters/enemies/gozu/fire/gozu_flame.gd")
const EMBERS := 120
const EMBER_TIME := 2.4
const FADE := 1.4
const SCENE_FADE := 1.9
const DUST := Color(0.5, 0.36, 0.25, 0.4)

var _bodies: Array[MeshInstance3D] = []
var _shade := StandardMaterial3D.new()


func _init() -> void:
	_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH


func begin(boss: ArenaBoss) -> void:
	fade = SCENE_FADE if boss.get_tree().paused else FADE
	mist = DUST
	super(boss)
	var fire := Flame.FIRE.instantiate()
	var embers: GPUParticles3D = fire.get_node(^"Embers")
	fire.remove_child(embers)
	fire.free()
	var motion: ParticleProcessMaterial = embers.process_material.duplicate()
	motion.emission_sphere_radius = 1.0
	motion.emission_shape_scale = BODY
	motion.scale_min = 0.9
	motion.scale_max = 1.9
	motion.initial_velocity_min = 0.3
	motion.initial_velocity_max = 0.9
	embers.process_material = motion
	embers.amount = EMBERS
	embers.lifetime = EMBER_TIME
	embers.position = HEART
	add_child(embers)
	create_tween().tween_callback(embers.set_emitting.bind(false)).set_delay(fade * 0.8)


func _show(left: float) -> void:
	for body in _bodies:
		if is_instance_valid(body):
			body.transparency = 1.0 - left
	_shade.albedo_color.a = left


func _make_faint(mesh: MeshInstance3D) -> void:
	var shade: MeshInstance3D = mesh.duplicate()
	for child in shade.get_children():
		child.free()
	shade.material_override = _shade
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mesh.add_sibling(shade)
	var front := StandardMaterial3D.new()
	front.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	front.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	front.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	front.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	front.render_priority = 1
	var look: Material = mesh.get_active_material(0).duplicate()
	look.render_priority = 2
	look.next_pass = front
	mesh.material_override = look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bodies.append(mesh)
