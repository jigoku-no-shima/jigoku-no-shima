## Mezu goes with his spear and his chains, in pale mist
extends "res://characters/enemies/boss/boss_farewell.gd"

var _looks: Array[StandardMaterial3D] = []


func begin(boss: ArenaBoss) -> void:
	mist = Color(mist * (boss as MezuBoss).air_light(), 1.0)
	super(boss)


func _show(left: float) -> void:
	for look in _looks:
		look.albedo_color.a = left
	if is_instance_valid(_boss):
		(_boss as MezuBoss).look.fade_chains(left)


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
