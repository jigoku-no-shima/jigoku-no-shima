class_name PlayerFeet
extends NpcTurnSteps

const REACH := 0.34
const SOLE: Array[float] = [-0.03, 0.02, 0.07]
const ANKLE := 0.043
const BLEND := 7.0
const LEVEL := 0.06
const FOLD := 0.1
const KNEE := 0.14
const SLIDE_STEP := 0.04
const SLIDES := 8
const PAPER := &"laid_paper"
const SETTLE := 24.0
const RISE := 45.0
const WALKS_ON: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Talk", &"Block", &"Drink"]
const SWING := 0.42
const LANDS: Dictionary[String, float] = {"l": 0.5, "r": 1.0}
const STROLLS := 0.6
const STRIDES := 1.6
const STOOPS := 0.04
const NEAR_TREADS: Array[float] = [-0.16, -0.08, 0.0, 0.08, 0.16]
const SLOWEST_STEP := 0.26
const FASTEST_STEP := 0.1
const FURTHEST := 0.2
const HEEDS := 5.0
const DRIFTS := 0.13
const HIPS := 16.0
const LONGEST_FRAME := 0.04
const CARRIED_OFF := 1.2
const STRETCH := 0.93
const TUCK := 0.12
const ACROSS := 0.4
const STAYS := 4
const TRAILS := 0.4
const LOST := 0.6
const COMMITS := 0.5
const QUICKEST := 9.0

@export var player: Player

var _on := 0.0
var _stairs := false
var _treads := false
var _raised := false
var _uphill := Vector3.ZERO
var _at: Dictionary[String, Vector3] = {}
var _off: Dictionary[String, Vector3] = {}
var _under: Dictionary[String, float] = {}
var _done: Dictionary[String, float] = {}
var _takes: Dictionary[String, float] = {}
var _aims: Dictionary[String, Vector3] = {}
var _hips := 0.0
var _hips_speed := 0.0
var _phase := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var here := player.get_global_transform_interpolated().origin
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var feet: Dictionary[String, Transform3D] = {}
	for side in SIDES:
		feet[side] = world * skeleton.get_bone_global_pose(_bones["foot." + side])
	var lands := player.is_on_floor()
	_look_under(here, feet)
	if _on == 0.0:
		if not lands or not _raised:
			return
		_begin(here, feet)
	elif SIDES.any(func(side: String) -> bool: return absf(_under[side] - here.y) > CARRIED_OFF):
		_begin(here, feet)
	_treads = _treads or _stairs
	_on = move_toward(_on, 1.0 if lands and _raised else 0.0, BLEND * delta)
	if lands and _treads and player.state_machine.current_state.name in WALKS_ON:
		_walk_the_treads(here, feet, delta)
	else:
		_follow_the_ground(here, feet, delta)
	var part := smoothstep(0.0, 1.0, _on)
	var body := skeleton.get_bone_parent(_bones["upperleg.l"])
	var pose := skeleton.get_bone_global_pose(body)
	pose.origin += world.basis.inverse() * Vector3(0.0, _hips * part, 0.0)
	skeleton.set_bone_global_pose(body, pose)
	for side in SIDES:
		var foot := feet[side]
		foot.origin += _off[side] * part
		var hip := world * skeleton.get_bone_global_pose(_bones["upperleg." + side]).origin
		foot.origin.y = minf(foot.origin.y, maxf(hip.y - TUCK, feet[side].origin.y))
		if _treads:
			foot.origin = hip + _within_reach(foot.origin - hip, side)
		_pose_leg(side, world.affine_inverse() * foot)


func _within_reach(way: Vector3, side: String) -> Vector3:
	var skeleton := get_skeleton()
	var knee := skeleton.get_bone_global_pose(_bones["lowerleg." + side]).origin
	var leg := skeleton.get_bone_global_pose(_bones["upperleg." + side]).origin.distance_to(knee) + knee.distance_to(skeleton.get_bone_global_pose(_bones["foot." + side]).origin)
	var free := leg * STRETCH
	var over := way.length() - free
	return way if over <= 0.0 else way.normalized() * (leg - (leg - free) * exp(-over / (leg - free)))


func _begin(here: Vector3, feet: Dictionary[String, Transform3D]) -> void:
	_hips = 0.0
	_hips_speed = 0.0
	_treads = false
	for side in SIDES:
		_at[side] = feet[side].origin
		_off[side] = Vector3.ZERO
		_under[side] = here.y
		_done[side] = 1.0
		_takes[side] = SLOWEST_STEP


func _look_under(here: Vector3, feet: Dictionary[String, Transform3D]) -> void:
	_stairs = false
	_raised = false
	for spot: Vector3 in [here, feet["l"].origin, feet["r"].origin]:
		_tread(spot, here.y)
	var normal := player.get_floor_normal()
	_uphill = Vector3(-normal.x, 0.0, -normal.z) / maxf(normal.y, 0.1) if _stairs else Vector3.ZERO


func _follow_the_ground(here: Vector3, feet: Dictionary[String, Transform3D], delta: float) -> void:
	var rise: Dictionary[String, float] = {}
	for side in SIDES:
		var ground := _ground(feet[side].origin, here.y) if _raised else here.y
		var rate := (12.0 if _treads else RISE if ground > _under[side] else SETTLE)
		_under[side] = clampf(lerpf(_under[side], ground, 1.0 - exp(-rate * delta)), here.y - REACH, here.y + REACH)
		rise[side] = _under[side] - here.y
		_off[side] = (_off[side] * exp(-12.0 * delta)) * Vector3(1.0, 0.0, 1.0) + Vector3.UP * rise[side]
		_at[side] = feet[side].origin + _off[side]
		_done[side] = 1.0
	var target := maxf(minf(rise["l"], rise["r"]), maxf(rise["l"], rise["r"]) - FOLD)
	_hips = lerpf(_hips, target, 1.0 - exp(-12.0 * delta)) if _treads else target
	_hips_speed = 0.0


func _walk_the_treads(here: Vector3, feet: Dictionary[String, Transform3D], delta: float) -> void:
	var going := player.get_real_velocity() * Vector3(1.0, 0.0, 1.0)
	var moves := going.length() > STROLLS
	var pace := clampf(fposmod(player.moves._phase - _phase, 1.0) / delta, 0.5, 6.0)
	_phase = player.moves._phase
	var left: Dictionary[String, float] = {}
	for side in SIDES:
		_at[side] = feet[side].origin + (_at[side] - feet[side].origin).limit_length(LOST)
		left[side] = fposmod(LANDS[side] - _phase, 1.0)
		if _done[side] >= 1.0:
			_takes[side] = clampf(left[side] / pace if moves and left[side] < SWING else SLOWEST_STEP, FASTEST_STEP, SLOWEST_STEP)
		if _done[side] >= 1.0 or _done[side] < COMMITS:
			_aims[side] = _goal(here, side, feet[side], going, _takes[side] * (1.0 - fmod(_done[side], 1.0)) if moves else 0.0)
	for side in SIDES:
		var other := _done["r" if side == "l" else "l"]
		if _done[side] >= 1.0 and _wants_step(side, feet[side].origin, left[side], moves, other):
			_done[side] = 0.0
	for side in SIDES:
		if _done[side] < 1.0:
			_swing(side, _takes[side], going.length(), delta)
		_off[side] = _at[side] - feet[side].origin
	var target := lerpf(_hip_target() - here.y, _along_the_flight(here), smoothstep(STROLLS, STRIDES, going.length()))
	var frame := minf(delta, LONGEST_FRAME)
	_hips_speed += (HIPS * HIPS * (target - _hips) - 2.0 * HIPS * _hips_speed) * frame
	_hips += _hips_speed * frame


func _hip_target() -> float:
	var heights: Array[float] = []
	for side in SIDES:
		heights.append(maxf(_aims[side].y, _under[side]) if _done[side] < 1.0 else _under[side])
	return maxf((heights[0] + heights[1]) * 0.5, maxf(heights[0], heights[1]) - FOLD)


func _along_the_flight(here: Vector3) -> float:
	var sum := 0.0
	for reach in NEAR_TREADS:
		var spot := here + _uphill.normalized() * reach
		var base := _base(spot, here)
		var top := _tread(spot, base)
		sum += top - base if top > -INF else 0.0
	return sum / NEAR_TREADS.size() - STOOPS


func _goal(here: Vector3, side: String, foot: Transform3D, going: Vector3, wait: float) -> Vector3:
	var spot := foot.origin
	var toes := _toes(side, foot.basis)
	if wait > 0.0:
		var way := going.normalized()
		var aside := (foot.origin - here) * Vector3(1.0, 0.0, 1.0)
		spot = here + aside - way * aside.dot(way) + going * wait + (going * 0.12).limit_length(FURTHEST)
	var found := Vector3.INF
	if wait == 0.0 or absf(going.normalized().dot(_uphill.normalized())) < ACROSS:
		if absf(_under["l"] - _under["r"]) < LEVEL:
			found = _foothold(spot, here, toes, _under[side], STAYS)
		if found == Vector3.INF:
			found = _foothold(spot, here, toes, _tread(here, here.y), SLIDES)
	if found == Vector3.INF:
		found = _foothold(spot, here, toes, -INF, SLIDES)
	return found if found != Vector3.INF else Vector3(spot.x, _ground(spot, _base(spot, here)), spot.z)


func _base(spot: Vector3, here: Vector3) -> float:
	return here.y + clampf((spot - here).dot(_uphill), -0.6, 0.6)


func _toes(side: String, foot: Basis) -> Vector3:
	var rest := get_skeleton().get_bone_global_rest(_bones["foot." + side]).basis
	return (foot * (rest.inverse() * Vector3.BACK) * Vector3(1.0, 0.0, 1.0)).normalized()


func _foothold(spot: Vector3, here: Vector3, toes: Vector3, level: float, slides: int) -> Vector3:
	var along := _uphill.normalized() if _uphill.length() > 0.1 else toes
	for i in slides * 2 + 1:
		var at := spot + along * SLIDE_STEP * ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var base := _base(at, here)
		var top := _tread(at + toes * SOLE[1], base)
		if top == -INF or (level > -INF and absf(top - level) > LEVEL):
			continue
		if absf(_tread(at + toes * SOLE[0], base) - top) > LEVEL or absf(_tread(at + toes * SOLE[2], base) - top) > LEVEL:
			continue
		if level > -INF and _tread(at - player.armature.global_basis.z.normalized() * KNEE, base) - top > LEVEL:
			continue
		return Vector3(at.x, top, at.z)
	return Vector3.INF


func _wants_step(side: String, foot: Vector3, left: float, moves: bool, other: float) -> bool:
	if moves:
		var trails := Vector2(foot.x - _at[side].x, foot.z - _at[side].z).length() > TRAILS
		return _need(side) > 0.05 and (trails or (left < SWING and left > 0.1))
	return other >= 1.0 and _need(side) > DRIFTS and _need(side) >= _need("r" if side == "l" else "l")


func _need(side: String) -> float:
	return Vector2(_aims[side].x - _at[side].x, _aims[side].z - _at[side].z).length() + absf(_aims[side].y - _under[side]) * HEEDS


func _swing(side: String, wait: float, speed: float, delta: float) -> void:
	var goal := _aims[side]
	var before := _done[side]
	var now := minf(before + delta / wait, 1.0)
	var climbs := goal.y > _under[side]
	var moved := _share(smoothstep(0.0, 1.0, before), smoothstep(0.0, 1.0, now))
	var lifted := _share(_height(before, climbs), _height(now, climbs))
	var from := Vector3(_at[side].x, _under[side], _at[side].z)
	var to := Vector3(lerpf(from.x, goal.x, moved), lerpf(from.y, goal.y, lifted), lerpf(from.z, goal.z, moved))
	to = from + (to - from).limit_length((QUICKEST + speed) * delta)
	_under[side] = to.y
	_at[side] = to + Vector3.UP * (ANKLE + sin(now * PI) * LIFT)
	_done[side] = now if now < 1.0 or to.distance_to(goal) < 0.01 else 0.99


func _height(done: float, climbs: bool) -> float:
	return smoothstep(0.0, 0.75, done) if climbs else smoothstep(0.25, 1.0, done)


func _share(before: float, now: float) -> float:
	return (now - before) / (1.0 - before) if before < 1.0 else 1.0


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
