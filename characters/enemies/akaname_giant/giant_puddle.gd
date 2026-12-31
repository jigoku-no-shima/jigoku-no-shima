extends "res://characters/enemies/akaname/akaname_puddle.gd"

const SAG := preload("res://characters/enemies/akaname_giant/giant_melt.gdshader")
const OVER_BONES := 0.35
const WIDE := 0.66


func _init() -> void:
	super()
	size = 2.4
	rings = 12
	spokes = 24
	longest_half = 1.3
	melt_look = SAG
	grows = 2.6
	melts = 2.4
	eyes_settle = Vector2(0.3, 1.8)
	eyes_sink = Vector2(2.55, 2.95)
	eye_up = 0.0
	eye_grows = 0.15
	dries = Vector2(4.2, 7.0)
	_look.set_shader_parameter(&"wide", WIDE)


func swallow(body: Node3D, skin: MeshInstance3D, skeleton: Skeleton3D) -> void:
	super(body, skin, skeleton)
	for mesh: MeshInstance3D in body.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		mesh.set_surface_override_material(0, _melting)
		mesh.material_overlay = null
	var highest := 0.0
	for bone in skeleton.get_bone_count():
		highest = maxf(highest, (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin.y - global_position.y)
	_melting.set_shader_parameter(&"tall", highest + OVER_BONES)
	var half: Vector2 = _look.get_shader_parameter(&"half_way") * size
	_melting.set_shader_parameter(&"half_way", Vector3(half.x, 0.0, half.y))


func _swallowed() -> void:
	if get_tree().paused:
		_body.hide()
	else:
		super()
