class_name PlayerGaze
extends SkeletonModifier3D

const YAW_LIMIT := deg_to_rad(52.0)
const PITCH_LIMIT := deg_to_rad(20.0)
const BEHIND := deg_to_rad(115.0)
const HEAD := "head"

var _turn := Vector2.ZERO


func follow(player: Player, on: bool, busy: bool, delta: float) -> void:
	var goal := Vector2.ZERO
	if on and not busy and not player.is_talking and player.anim_tree.active:
		var yaw := angle_difference(player.armature.global_rotation.y, player.spring_arm_pivot.global_rotation.y)
		if absf(yaw) < BEHIND:
			goal = Vector2(clampf(yaw * 0.8, -YAW_LIMIT, YAW_LIMIT), clampf(player.spring_arm.rotation.x * 0.6, -PITCH_LIMIT, PITCH_LIMIT))
	_turn = _turn.lerp(goal, 1.0 - exp(-7.0 * delta))


func _process_modification_with_delta(_delta: float) -> void:
	if _turn.length_squared() < 0.0001:
		return
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(HEAD)
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, -_turn.y) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
