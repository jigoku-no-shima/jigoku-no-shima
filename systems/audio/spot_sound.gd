extends RefCounted

static func play_at(parent: Node, sound: AudioStream, at: Vector3, reach: float = 45.0, loudness: float = 0.0, pitch: float = 1.0) -> void:
	var camera := parent.get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(at) > reach:
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = sound
	speaker.bus = &"SFX"
	speaker.volume_db = loudness
	speaker.pitch_scale = pitch
	speaker.max_distance = reach
	speaker.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(speaker)
	speaker.global_position = at
	speaker.finished.connect(speaker.queue_free)
	speaker.play()
