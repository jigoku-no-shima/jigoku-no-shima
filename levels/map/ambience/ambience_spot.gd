extends AudioStreamPlayer3D

const LOOK_SECONDS := 0.2
const FADE := 1.5

@export var along: Node3D

var _wait := randf() * LOOK_SECONDS
var _level := 0.0

@onready var _loudness: float = db_to_linear(volume_db)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_SECONDS
		_follow()
	_level = move_toward(_level, 1.0 if _is_near() else 0.0, delta / FADE)
	if _level <= 0.0:
		stop()
		return
	volume_linear = _loudness * _level
	if not playing:
		play(randf() * stream.get_length())


func _is_near() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and (along if along != null else self as Node3D).is_visible_in_tree() \
		and camera.global_position.distance_to(global_position) < max_distance


func _follow() -> void:
	var camera := get_viewport().get_camera_3d()
	if along == null or camera == null:
		return
	var from := camera.global_position
	var path := along as Path3D
	if path != null:
		global_position = path.to_global(path.curve.get_closest_point(path.to_local(from)))
		return
	var nearest := INF
	for child: Node3D in along.find_children("*", "Node3D", false, false):
		var away := child.global_position.distance_to(from)
		if away < nearest:
			nearest = away
			global_position = child.global_position
