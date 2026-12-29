## The hero bends down and holds something out low enough for a child
extends "res://characters/npcs/lantern_hands.gd"

const PALM := 0.035


func _process_modification_with_delta(_delta: float) -> void:
	if reach <= 0.0:
		return
	_find_arms()
	_lean_over()
	for i in SIDES.size():
		_reach_for(SIDES[i], get_skeleton().global_transform.affine_inverse() * goals[i], reach)


func _find_arms() -> void:
	if not _arms.is_empty():
		return
	var skeleton := get_skeleton()
	for side in SIDES:
		for bone: String in ["upperarm.", "lowerarm."]:
			_arms[bone + side] = skeleton.find_bone(bone + side)
	_lower = skeleton.get_bone_rest(skeleton.find_bone("hand.l")).origin.length() + PALM
