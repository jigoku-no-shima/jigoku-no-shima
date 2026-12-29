extends Node3D

const LOOK := preload("res://characters/enemies/enma/enma_ember.gdshader")
const SIZE := 11.2
const FACE := 0.4592
const HOVER := 5.0
const HOVER_OVER_FIRST := 8.6
const SINK := 0.24
const LEAVE := 0.45

var _look := ShaderMaterial.new()

static func spawn(parent: Node, mesh: Mesh, place: Transform3D, seconds: float, hover := HOVER) -> Node3D:
	var verdict: Node3D = new()
	parent.add_child(verdict)
	verdict.global_transform = place
	verdict._come(mesh, seconds, hover)
	return verdict

func _come(mesh: Mesh, seconds: float, hover: float) -> void:
	_look.shader = LOOK
	_look.set_shader_parameter(&"own", 1.0)
	_look.set_shader_parameter(&"grain", 26.0)
	_look.set_shader_parameter(&"near_fade", 5.0)
	_look.set_shader_parameter(&"shown", 0.0)
	var stamp := MeshInstance3D.new()
	stamp.mesh = mesh
	stamp.material_override = _look
	stamp.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * SIZE), Vector3.UP * (hover + FACE * SIZE))
	add_child(stamp)
	var tween := create_tween()
	tween.tween_method(_show_part, 0.0, 1.0, minf(0.55, seconds - SINK))
	tween.tween_interval(maxf(seconds - SINK - 0.55, 0.0))
	tween.tween_property(stamp, ^"position:y", FACE * SIZE, SINK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.16)
	tween.tween_method(_show_part, 1.0, 0.0, LEAVE)
	tween.tween_callback(queue_free)

func _show_part(amount: float) -> void:
	_look.set_shader_parameter(&"shown", amount)
