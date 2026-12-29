extends SkeletonModifier3D

const FOLDS_AT := 0.85
const FOLD_TIME := 0.55
const BEAT := 21.0
const STEP := 17.0

var _time := 0.0


func _process_modification_with_delta(delta: float) -> void:
	_time += delta
	var skeleton := get_skeleton()
	var fold := smoothstep(FOLDS_AT, FOLDS_AT + FOLD_TIME, _time)
	var wild := 1.0 - fold * 0.75
	var leap := sin(clampf(_time / 0.34, 0.0, 1.0) * PI)
	var twist := sin(_time * BEAT * 0.5) * 0.45 * wild
	var body := skeleton.find_bone("body")
	var at := skeleton.get_bone_pose_position(body)
	at.y += leap * 0.2 + absf(sin(_time * STEP * 0.5)) * 0.05 * wild - fold * 0.12
	_set_part(body, at, Basis.from_euler(Vector3(lerpf(-0.28 + 0.2 * sin(_time * 9.0), 0.75, fold), twist, sin(_time * 13.0) * 0.16 * wild)))
	_bend(&"head", Vector3(lerpf(-0.5, 0.35, fold) + 0.12 * sin(_time * 19.0), sin(_time * 15.0) * 0.5 * wild, 0.0))
	for side: float in [1.0, -1.0]:
		var hand := "l" if side > 0.0 else "r"
		var beat := _time * BEAT + (0.0 if side > 0.0 else PI * 0.8)
		var up := lerpf(0.75 + 0.45 * sin(beat), -0.35, fold)
		_aim("upperarm." + hand, Vector3(side * 0.85, up, 0.35 + 0.45 * cos(beat) + fold * 0.4))
		_aim("lowerarm." + hand, Vector3(side * lerpf(0.15 + 0.5 * cos(beat * 1.3), -0.5, fold), up + lerpf(0.7, 0.55, fold), 0.5 + 0.35 * sin(beat * 1.3)))
		var kick := maxf(sin(_time * STEP * 0.5 + (0.0 if side > 0.0 else PI)), leap) * wild
		kick = maxf(kick, fold * 0.8)
		_aim("upperleg." + hand, Vector3(side * 0.22, -1.0, 1.05 * kick))
		_aim("lowerleg." + hand, Vector3(side * 0.08, -1.0, -1.15 * kick))


func _set_part(bone: int, at: Vector3, turn: Basis) -> void:
	var skeleton := get_skeleton()
	skeleton.set_bone_pose_position(bone, at)
	skeleton.set_bone_pose_rotation(bone, turn.get_rotation_quaternion())


func _bend(bone_name: StringName, turn: Vector3) -> void:
	get_skeleton().set_bone_pose_rotation(get_skeleton().find_bone(bone_name), Quaternion.from_euler(turn))


func _aim(bone_name: StringName, toward: Vector3) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), toward.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
