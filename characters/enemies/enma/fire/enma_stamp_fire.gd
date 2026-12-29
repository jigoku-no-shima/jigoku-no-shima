## Fire round the upper rim of the stamp in his hand
extends "res://characters/enemies/gozu/fire/gozu_horns.gd"

const EDGE := preload("res://characters/enemies/enma/fire/enma_stamp_edge.gdshader")
const FLOOR := "res://characters/enemies/enma/fire/enma_fire.glsl"
const RIM := Vector3(0.19, 0.19, -0.13)
const HIGH := GRID.y * 0.025
const UNDER := 0.45

var _edge: MultiMeshInstance3D


static func round_stamp(parent: Node, stamp: MeshInstance3D) -> MeshInstance3D:
	var fire: MeshInstance3D = new()
	fire._head = stamp
	for side: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
		fire._points.append(Vector3(RIM.x * side.x, RIM.y * side.y, RIM.z))
	fire._edge = _glowing(stamp)
	parent.add_child(fire)
	return fire


static func _glowing(stamp: MeshInstance3D) -> MultiMeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = EDGE
	var edge := MultiMeshInstance3D.new()
	edge.multimesh = MultiMesh.new()
	edge.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	edge.multimesh.mesh = stamp.mesh
	edge.multimesh.instance_count = 1
	edge.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	edge.material_override = look
	edge.layers = EnmaBoss.BODY_LAYER
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.hide()
	stamp.add_child(edge)
	return edge


func _enter_tree() -> void:
	super()
	if Sim.can_run():
		Sim.prepare(FLOOR)


func _exit_tree() -> void:
	super()
	Sim.drop_spare(SOURCE)


func _give_back() -> void:
	Sim.give(_sim)


func burn(amount: float) -> void:
	strength = amount
	_edge.visible = amount > 0.0
	(_edge.material_override as ShaderMaterial).set_shader_parameter(&"strength", amount)
	if amount <= 0.0:
		put_away()
	elif Sim.can_run():
		light()


func _place() -> void:
	var middle := _head.global_transform * Vector3(0.0, 0.0, RIM.z)
	var back := ((get_parent().get_parent() as Node3D).global_basis.z * Vector3(1, 0, 1)).normalized()
	global_transform = Transform3D(Basis(Vector3.UP.cross(back), Vector3.UP, back).scaled(Vector3.ONE * HIGH), middle + Vector3.DOWN * UNDER)
