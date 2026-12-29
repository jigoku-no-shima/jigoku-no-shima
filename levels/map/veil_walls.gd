extends Node3D

const VEIL := 0.78
const SPEED := 5.0
const SIDE := 0.6
const STOP := 0.5

@export var half_width: float = 3.6

var _veils: Dictionary[Node3D, float] = {}
var _looks: Dictionary[Node3D, Array] = {}


func _ready() -> void:
	for bay: Node3D in get_children():
		if bay.is_in_group(&"camera_ignore"):
			_veils[bay] = 0.0
			_looks[bay] = bay.find_children("*", "MeshInstance3D", true, false)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if camera == null or player == null:
		return
	for bay in _veils:
		var goal := VEIL if _hides(bay, camera.global_position, player.global_position + Vector3.UP * STOP) else 0.0
		if _veils[bay] == goal:
			continue
		_veils[bay] = move_toward(_veils[bay], goal, SPEED * delta)
		for mesh: MeshInstance3D in _looks[bay]:
			mesh.set_instance_shader_parameter(&"veil", _veils[bay])


func _hides(bay: Node3D, eye: Vector3, hero: Vector3) -> bool:
	var from := bay.to_local(eye)
	var to := bay.to_local(hero)
	if (from.z + SIDE * signf(to.z)) * to.z >= 0.0 or absf(to.z) > 6.0:
		return false
	var across := lerpf(from.x, to.x, clampf(from.z / (from.z - to.z), 0.0, 1.0)) if from.z * to.z < 0.0 else from.x
	return absf(across) < half_width
