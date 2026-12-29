extends Node3D

const JOINTS: Array[StringName] = [&"upperleg.l", &"lowerleg.l", &"upperleg.r", &"lowerleg.r"]

@onready var _look: ShaderMaterial = ($samurai_armor_item/samurai_armor as MeshInstance3D).material_override

var _skeleton: Skeleton3D


func _ready() -> void:
	var bone := get_parent() as BoneAttachment3D
	set_process(bone != null)
	if bone != null:
		_skeleton = bone.get_skeleton()


func _process(_delta: float) -> void:
	var here := global_transform.affine_inverse() * _skeleton.global_transform
	var legs := PackedVector3Array()
	for joint in JOINTS:
		legs.append(here * _skeleton.get_bone_global_pose(_skeleton.find_bone(joint)).origin)
	_look.set_shader_parameter(&"legs", legs)
	_look.set_shader_parameter(&"lift", 1.0)
