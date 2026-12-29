extends AudioStreamPlayer3D

const LOOK_SECONDS := 0.5

@export var on: bool = true

var _wait := randf() * LOOK_SECONDS

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK_SECONDS
	var camera := get_viewport().get_camera_3d()
	var near := on and camera != null and camera.global_position.distance_to(global_position) < max_distance
	if near and not playing:
		play(randf() * stream.get_length())
	elif playing and not near:
		stop()
