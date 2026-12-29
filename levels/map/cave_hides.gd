extends Node

const MOUTH_REACH := 32.0
const CAVE_SIGHT := 100.0

@export var darkness: Area3D
@export var outside: Array[Node3D] = []
@export var inside: Array[Node3D] = []
@export var mouths: Array[Vector3] = []

var _hidden := false
var _cave_hidden := false


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var deep: bool = player != null and darkness.is_dark() and _is_far(player, MOUTH_REACH)
	if deep != _hidden:
		_hidden = deep
		for part in outside:
			part.visible = not deep
	var away: bool = player != null and not darkness.is_dark() and _is_far(player, CAVE_SIGHT) and _is_far(get_viewport().get_camera_3d(), CAVE_SIGHT)
	if away != _cave_hidden:
		_cave_hidden = away
		for part in inside:
			part.visible = not away


func _is_far(from: Node3D, reach: float) -> bool:
	return from == null or mouths.all(func(mouth: Vector3) -> bool: return mouth.distance_to(from.global_position) > reach)
