extends SkeletonModifier3D

var clip: Animation
var time := 0.0

var _bones: PackedInt32Array = []


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if _bones.is_empty():
		for track in clip.get_track_count():
			_bones.append(skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames()))
	for track in clip.get_track_count():
		if _bones[track] == -1:
			continue
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(_bones[track], clip.rotation_track_interpolate(track, time))
		else:
			skeleton.set_bone_pose_position(_bones[track], clip.position_track_interpolate(track, time))
