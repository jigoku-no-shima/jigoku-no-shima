class_name PlayerFeet
extends NpcTurnSteps

const REACH := 0.34
const SOLE: Array[float] = [-0.03, 0.02, 0.07]
const SETTLE := 24.0
const BLEND := 9.0
const LEVEL := 0.06
const FOLD := 0.1
const SLIDE_STEP := 0.04
const SLIDES := 8
const KNEE := 0.14
const SLIDE_EASE := 12.0
const STANDS := 0.3
const PAPER := &"laid_paper"

@export var player: Player

var _on := 0.0
var _under: Dictionary[String, float] = {"l": 0.0, "r": 0.0}
var _slide: Dictionary[String, Vector3] = {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _stairs := false
var _raised := false


func _process_modification_with_delta(delta: float) -> void:
	var base := player.get_global_transform_interpolated().origin.y
	if not player.is_on_floor():
		_on = 0.0
		return
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var feet: Dictionary[String, Transform3D] = {}
	var ground: Dictionary[String, float] = {}
	_stairs = false
	_raised = false
	for side in SIDES:
		feet[side] = world * skeleton.get_bone_global_pose(_bones["foot." + side])
		ground[side] = _ground(feet[side].origin, base)
	if _on == 0.0:
		if not _raised:
			return
		_under = {"l": base, "r": base}
		_slide = {"l": Vector3.ZERO, "r": Vector3.ZERO}
	_on = move_toward(_on, 1.0 if _raised else 0.0, BLEND * delta)
	var steps := {"l": Vector3.ZERO, "r": Vector3.ZERO}
	if _stairs and Vector2(player.velocity.x, player.velocity.z).length() < STANDS:
		_stand_on_one_step(feet, ground, steps, base)
	var rise: Dictionary[String, float] = {}
	for side in SIDES:
		_slide[side] = _slide[side].lerp(steps[side], 1.0 - exp(-SLIDE_EASE * delta))
		_under[side] = clampf(lerpf(_under[side], ground[side] if _raised else base, 1.0 - exp(-SETTLE * delta)), base - REACH, base + REACH)
		rise[side] = (_under[side] - base) * _on
	var body := skeleton.get_bone_parent(_bones["upperleg.l"])
	var pose := skeleton.get_bone_global_pose(body)
	pose.origin += world.basis.inverse() * Vector3(0.0, maxf(minf(rise["l"], rise["r"]), maxf(rise["l"], rise["r"]) - FOLD), 0.0)
	skeleton.set_bone_global_pose(body, pose)
	for side in SIDES:
		var foot := feet[side]
		foot.origin += _slide[side] * _on + Vector3(0.0, rise[side], 0.0)
		_pose_leg(side, world.affine_inverse() * foot)


func _ground(at: Vector3, base: float) -> float:
	var ahead := -player.armature.global_basis.z.normalized()
	var top := -INF
	for reach in SOLE:
		top = maxf(top, _tread(at + ahead * reach, base))
	return top if top > -INF else base


func _tread(at: Vector3, base: float) -> float:
	var hit := StairGround.under(player.get_world_3d().direct_space_state, at, base, REACH, [player.get_rid()])
	var top := -INF
	if not hit.is_empty() and not hit["collider"] is CharacterBody3D:
		_stairs = _stairs or hit.has("stairs")
		_raised = _raised or _stairs
		top = hit["position"].y
	for paper in get_tree().get_nodes_in_group(PAPER):
		var sheet: float = paper.top_at(at)
		if sheet > top:
			_raised = true
			top = sheet
	return top


## Both feet move to the step he stands over, with the heel on it and the toes and knee off the next riser
func _stand_on_one_step(feet: Dictionary[String, Transform3D], ground: Dictionary[String, float], steps: Dictionary, base: float) -> void:
	var home := _tread(player.get_global_transform_interpolated().origin, base)
	if home == -INF:
		return
	var ahead := -player.armature.global_basis.z.normalized()
	for side in SIDES:
		for i in SLIDES * 2 + 1:
			var aside := ahead * SLIDE_STEP * ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0)
			var at := feet[side].origin + aside
			if absf(_tread(at + ahead * SOLE[0], base) - home) < LEVEL and _ground(at, base) - home < LEVEL and _tread(at + ahead * KNEE, base) - home < LEVEL:
				steps[side] = aside
				ground[side] = _ground(at, base)
				break
