class_name NpcTurnSteps
extends SkeletonModifier3D

const SIDES: Array[String] = ["l", "r"]
const STEP := 0.22
const LIFT := 0.045
const SLIP := deg_to_rad(20.0)
const SETTLED := deg_to_rad(2.0)
const DRIFT := 0.02
const WALKS := 0.25

var npc: NPC
var steps := 0

var _bones: Dictionary[String, int] = {}
var _print: Dictionary[String, Transform3D] = {}
var _from: Dictionary[String, Transform3D] = {}
var _stepping := ""
var _step_time := 0.0
var _last := ""


func _ready() -> void:
	for side in SIDES:
		for bone: String in ["upperleg.", "lowerleg.", "foot."]:
			_bones[bone + side] = get_skeleton().find_bone(bone + side)


func is_stepping() -> bool:
	return not _print.is_empty()


func hand_over_feet() -> Dictionary[String, Transform3D]:
	var feet := _print.duplicate()
	_print.clear()
	_stepping = ""
	return feet


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var speed := npc.turn_speed()
	if Vector2(npc.velocity.x, npc.velocity.z).length() > WALKS or (_print.is_empty() and speed == 0.0):
		_print.clear()
		_stepping = ""
		return
	var wanted: Dictionary[String, Transform3D] = {}
	for side in SIDES:
		wanted[side] = world * skeleton.get_bone_global_pose(_bones["foot." + side])
		if not _print.has(side):
			_print[side] = wanted[side]
	if _stepping != "":
		_step_time += delta
	if _stepping == "" or _step_time >= STEP:
		_next_step(wanted, speed)
	if _print.is_empty():
		return
	for side in SIDES:
		var foot := _print[side]
		if side == _stepping:
			var ahead := Transform3D(Basis(Vector3.UP, speed * (STEP * 1.5 - _step_time)), Vector3.ZERO)
			var about := Transform3D(Basis.IDENTITY, npc.global_position)
			var goal := about * ahead * about.affine_inverse() * wanted[side]
			var done := smoothstep(0.0, 1.0, _step_time / STEP)
			foot = _from[side].interpolate_with(goal, done)
			foot.origin.y += sin(done * PI) * LIFT
			_print[side] = foot
		_pose_leg(side, world.affine_inverse() * foot)


func _next_step(wanted: Dictionary[String, Transform3D], speed: float) -> void:
	if _stepping != "":
		_last = _stepping
		_stepping = ""
	var worst := 0.0
	var turning := speed != 0.0
	for side in SIDES:
		var off := _print[side].basis.get_rotation_quaternion().angle_to(wanted[side].basis.get_rotation_quaternion())
		var far := _print[side].origin.distance_to(wanted[side].origin)
		var need := maxf(off / (SLIP if turning else SETTLED), far / (DRIFT * (3.0 if turning else 1.0)))
		if side == _last:
			need *= 0.5
		if need > 1.0 and need > worst:
			worst = need
			_stepping = side
	if _stepping != "":
		_from[_stepping] = _print[_stepping]
		_step_time = 0.0
		steps += 1
	elif not turning:
		_print.clear()


func _pose_leg(side: String, foot: Transform3D) -> void:
	var skeleton := get_skeleton()
	var hip := skeleton.get_bone_global_pose(_bones["upperleg." + side]).origin
	var knee := skeleton.get_bone_global_pose(_bones["lowerleg." + side]).origin
	var ankle := skeleton.get_bone_global_pose(_bones["foot." + side]).origin
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(ankle)
	var way := foot.origin - hip
	var length := clampf(way.length(), absf(upper - lower) + 0.005, (upper + lower) * 0.999)
	var along := way.normalized()
	var pole := knee - (hip + ankle) * 0.5 + Vector3.BACK * 0.04
	pole = (pole - along * pole.dot(along)).normalized()
	var ahead := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var bend := hip + along * ahead + pole * sqrt(maxf(upper * upper - ahead * ahead, 0.0))
	_point(_bones["upperleg." + side], bend - hip)
	_point(_bones["lowerleg." + side], hip + along * length - bend)
	var at := _bones["foot." + side]
	var pose := skeleton.get_bone_global_pose(at)
	pose.basis = foot.basis.orthonormalized()
	skeleton.set_bone_global_pose(at, pose)


func _point(bone: int, way: Vector3) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
