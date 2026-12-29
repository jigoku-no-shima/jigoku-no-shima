## Keeps the legs of a villager inside a long robe or skirt: the cloth is pushed out where a leg would come through
extends Node

const SHADER := preload("res://characters/npcs/skirt.gdshader")
const PARTS := 6
## On one knee: hip this low, knees this far apart in height, as parts of his height at the hip
const LOW := Vector2(0.65, 0.85)
const APART := Vector2(0.1, 0.3)
const KNEELING := 0.4

## Half width, height and half depth of the belt the cloth hangs from
@export var waist := Vector3(0.1, 0.45, 0.08)
## From the belt to the hem
@export var length_down := 0.28
## Half as thick as a leg in its trousers
@export var leg := 0.045
@export var foot := 0.075
## Part of the swing of the thighs the hem has in the model
@export var hang := 0.3
## Places in the painting: left, top, right, bottom
@export var cloth_area := Vector4(0.0, 0.0, 1.0, 0.5)
## Cloth that lies on top of the other
@export var over_area := Vector4(-1.0, -1.0, -1.0, -1.0)

var look: ShaderMaterial
## A scene lets him kneel: cloth hangs freer, or it folds roughly
var kneels := false

var _skeleton: Skeleton3D
var _body := -1
var _legs: Array[PackedInt32Array] = []
var _rests: Array[PackedVector3Array] = []
var _spots := PackedVector3Array()


func _ready() -> void:
	var npc := get_parent() as NPC
	await npc.ready
	if npc.gestures == null:
		return
	_skeleton = npc.gestures.get_skeleton()
	_body = _skeleton.find_bone(&"body")
	for side: String in ["l", "r"]:
		var bones := PackedInt32Array()
		var rests := PackedVector3Array()
		for bone: String in ["upperleg.", "lowerleg.", "foot."]:
			bones.append(_skeleton.find_bone(bone + side))
			rests.append(_skeleton.get_bone_global_rest(bones[-1]).origin)
		_legs.append(bones)
		_rests.append(rests)
	_dress()
	_skeleton.skeleton_updated.connect(_follow)


func _dress() -> void:
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", false, false):
		for surface in mesh.mesh.get_surface_count():
			var plain := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if plain == null or plain.resource_name != "cloth" or mesh.skin == null:
				continue
			look = ShaderMaterial.new()
			look.shader = SHADER
			look.set_shader_parameter(&"paint", plain.albedo_texture)
			look.set_shader_parameter(&"roughness", plain.roughness)
			look.set_shader_parameter(&"shine", plain.metallic_specular)
			for setting: StringName in [&"cloth_area", &"over_area", &"waist", &"length_down", &"leg", &"hang"]:
				look.set_shader_parameter(setting, get(setting))
			look.set_shader_parameter(&"hip", _rests[0][0].y)
			mesh.set_surface_override_material(surface, look)
			return


func _follow() -> void:
	if look == null:
		return
	var body := _moved(_body)
	var back := body.affine_inverse()
	_spots.clear()
	for i in 2:
		var joints: Array[Vector3] = []
		for k in 3:
			joints.append(back * _moved(_legs[i][k]) * _rests[i][k])
		for k in 2:
			for part in range(1, PARTS + 1):
				_spots.append(joints[k].lerp(joints[k + 1], float(part) / PARTS))
		var ankle := _rests[i][2]
		for ahead: float in [foot * -0.5, foot]:
			_spots.append(back * _moved(_legs[i][2]) * (ankle + Vector3(0.0, -ankle.y * 0.45, ahead)))
	look.set_shader_parameter(&"push", _kneeling_push() if kneels else 1.0)
	look.set_shader_parameter(&"to_body", back)
	look.set_shader_parameter(&"from_body", body)
	look.set_shader_parameter(&"spots", _spots)


func _kneeling_push() -> float:
	var tall := _rests[0][0].y
	var hip := (_moved(_legs[0][0]) * _rests[0][0]).y / tall
	var apart := absf((_moved(_legs[0][1]) * _rests[0][1]).y - (_moved(_legs[1][1]) * _rests[1][1]).y) / tall
	return maxf(smoothstep(LOW.x, LOW.y, hip), KNEELING * (1.0 - smoothstep(APART.x, APART.y, apart)))


func _moved(bone: int) -> Transform3D:
	return _skeleton.get_bone_global_pose(bone) * _skeleton.get_bone_global_rest(bone).affine_inverse()
