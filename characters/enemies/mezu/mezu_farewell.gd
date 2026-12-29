## How Mezu leaves: he, his spear and his shadow grow faint where he kneels, while pale mist drifts off him
extends Node3D

const SPRAY := preload("res://assets/vfx/spray_puff.tres")
const GUST := preload("res://assets/sfx/ambience/gust_1.ogg")
const FADE := 2.8
const MIST_TIME := 2.6
const DUST_TIME := 3.0
const LINGER := 0.5
const PALE := Color(0.76, 0.76, 0.73)
const DRIFT := Vector3(0.7, 0.35, 0.25)
const HEART := Vector3(0.0, 0.75, -0.25)
const BODY := Vector3(0.7, 0.6, 0.5)

var _looks: Array[StandardMaterial3D] = []
var _mezu: MezuBoss


func begin(mezu: MezuBoss) -> void:
	if mezu.get_tree().paused:
		process_mode = Node.PROCESS_MODE_ALWAYS
	_mezu = mezu
	mezu.get_parent().add_child(self)
	global_transform = mezu.global_transform
	for mesh: MeshInstance3D in mezu.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			_make_faint(mesh)
	var light := mezu.air_light()
	var drifts: Array[GPUParticles3D] = [
		_drift(30, MIST_TIME, 1.0, Color(PALE * light, 0.22)),
		_drift(70, DUST_TIME, 0.05, Color(PALE * light, 0.85)),
	]
	mezu.SpotSound.play_at(mezu.get_parent(), GUST, global_position + Vector3.UP, 45.0, -4.0)
	var going := create_tween()
	going.tween_method(_show, 1.0, 0.0, FADE).set_trans(Tween.TRANS_SINE)
	going.parallel().tween_callback(mezu.set_collision_layer.bind(0)).set_delay(FADE * 0.5)
	for drift in drifts:
		going.parallel().tween_callback(drift.set_emitting.bind(false)).set_delay(FADE * 0.75)
	going.tween_callback(_let_him_go.bind(mezu))
	going.tween_callback(queue_free).set_delay(DUST_TIME)


## He goes once the game runs again, his scene still needs him
func _let_him_go(mezu: MezuBoss) -> void:
	mezu.hide()
	mezu.create_tween().tween_callback(mezu.queue_free).set_delay(LINGER)


func _show(left: float) -> void:
	for look in _looks:
		look.albedo_color.a = left
	if is_instance_valid(_mezu):
		_mezu.look.fade_chains(left)


func _make_faint(mesh: MeshInstance3D) -> void:
	var look: StandardMaterial3D = mesh.get_active_material(0).duplicate()
	var shade: MeshInstance3D = mesh.duplicate()
	for child in shade.get_children():
		child.free()
	var shade_look: StandardMaterial3D = look.duplicate()
	shade_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	shade.material_override = shade_look
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mesh.add_sibling(shade)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.render_priority = 2
	var front := StandardMaterial3D.new()
	front.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	front.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	front.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	front.cull_mode = look.cull_mode
	front.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	front.render_priority = 1
	look.next_pass = front
	mesh.material_override = look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_looks.append_array([look, shade_look])


func _drift(count: int, seconds: float, size: float, color: Color) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_shape_scale = BODY
	motion.direction = DRIFT.normalized()
	motion.spread = 25.0
	motion.initial_velocity_min = DRIFT.length() * 0.6
	motion.initial_velocity_max = DRIFT.length() * 1.3
	motion.gravity = Vector3(0.0, 0.08, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = GroundBurst._soft_dot()
	look.albedo_color = color
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * size
	puff.material = look
	if size > 0.5:
		var cloud := SPRAY.material.duplicate() as ShaderMaterial
		cloud.set_shader_parameter(&"tint", color)
		puff.material = cloud
	var drift := GPUParticles3D.new()
	drift.process_material = motion
	drift.draw_pass_1 = puff
	drift.amount = count
	drift.lifetime = seconds
	drift.local_coords = false
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drift.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	drift.position = HEART
	add_child(drift)
	return drift
