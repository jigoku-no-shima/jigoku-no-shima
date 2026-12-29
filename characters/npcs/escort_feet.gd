class_name EscortFeet
extends NpcTurnSteps

const REACH := 0.28
const NEAR := 22.0
const SETTLE := 14.0

var _drop := 0.0
var _rise: Dictionary[String, float] = {"l": 0.0, "r": 0.0}
var _tilt: Dictionary[String, Vector3] = {"l": Vector3.UP, "r": Vector3.UP}


func _process_modification_with_delta(delta: float) -> void:
	if npc.distance_to_player() > NEAR or not npc.is_on_floor():
		_drop = 0.0
		return
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var base := npc.get_global_transform_interpolated().origin.y
	var ease_in := 1.0 - exp(-SETTLE * delta)
	var feet: Dictionary[String, Transform3D] = {}
	var lowest := 0.0
	for side in SIDES:
		feet[side] = world * skeleton.get_bone_global_pose(_bones["foot." + side])
		var under := _ground(feet[side].origin, base)
		_rise[side] = lerpf(_rise[side], under[0] as float, ease_in)
		_tilt[side] = _tilt[side].lerp(under[1] as Vector3, ease_in).normalized()
		lowest = minf(lowest, _rise[side])
	_drop = lerpf(_drop, lowest, ease_in)
	if absf(_drop) < 0.002 and absf(_rise["l"]) < 0.002 and absf(_rise["r"]) < 0.002:
		return
	var hips := _bones["upperleg.l"]
	var body := skeleton.get_bone_parent(hips)
	var pose := skeleton.get_bone_global_pose(body)
	pose.origin += world.basis.inverse() * Vector3(0.0, _drop, 0.0)
	skeleton.set_bone_global_pose(body, pose)
	for side in SIDES:
		var foot := feet[side]
		var lifted := clampf((foot.origin.y - base) / (REACH * 0.8), 0.0, 1.0)
		foot.origin.y += _rise[side]
		foot.basis = Basis(Quaternion(Vector3.UP, _tilt[side]).slerp(Quaternion.IDENTITY, lifted)) * foot.basis
		_pose_leg(side, world.affine_inverse() * foot)


func _ground(at: Vector3, base: float) -> Array:
	var hit := StairGround.under(npc.get_world_3d().direct_space_state, at, base, REACH, [npc.get_rid()])
	if hit.is_empty() or hit.collider is CharacterBody3D or (hit.normal as Vector3).y < 0.6:
		return [0.0, Vector3.UP]
	return [hit.position.y - base, hit.normal]
