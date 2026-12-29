## Keeps her free hand off the doll in her other arm, whatever that hand does
extends "res://characters/npcs/doll_offer.gd"

const ALONG_HAND := 0.03
const LOW := -0.045
const HIGH := 0.055
const ROOM := 0.06

## The doll in the space of the skeleton
var doll := Transform3D.IDENTITY
var amount := 0.0


func _process_modification_with_delta(_delta: float) -> void:
	if amount <= 0.0:
		return
	_find_arms()
	var palm := _palm("r")
	var along := get_skeleton().get_bone_global_pose(_arms["lowerarm.r"]).basis.y.normalized() * ALONG_HAND
	var near := Geometry3D.get_closest_points_between_segments(palm - along, palm + along, doll * (Vector3.UP * LOW), doll * (Vector3.UP * HIGH))
	var off := near[0] - near[1]
	if off.length() < ROOM:
		var way := (off * Vector3(1.0, 0.3, 1.0) + Vector3(-0.01, 0.0, 0.01)).normalized()
		_reach_for("r", palm + way * (ROOM - off.length()), amount)
