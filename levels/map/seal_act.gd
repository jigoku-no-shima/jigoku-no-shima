## The hero takes the Gate Seal from his back, sets it into the slot with both hands, pushes it home and turns it
extends HandAct

const SealHands := preload("res://levels/map/seal_hands.gd")
const TorchAside := preload("res://levels/map/torch_aside.gd")
const LEAD_IN := 0.5
const REACH_BACK := 1.1
const ROUND := 2.95
const LOOKED := 3.55
const AT_SLOT := 4.25
const ON_FACE := 4.9
const WIND_UP := 5.1
const HOME := 5.3
const GRIPPED := 5.5
const TURNED := 6.2
const HANDS_OFF := 6.45
const LENGTH := 7.0
const RADIUS := 0.203
const FACE := 0.062
const FRONT := 0.055
const HOLD := deg_to_rad(22.0)
const RIM_IN := 0.022
const RIM_UP := 0.0016
const CLOSES_BEFORE := 0.12
const LETS_GO: Array[float] = [0.05, 0.3]
const GOES_FOR := 0.42
const ON_LIP := 0.055
const PALMS_APART := 0.115
const BACK_TWIST := -0.5
const LUNGE := 0.07
const BEND_BACK := deg_to_rad(8.0)
const BEND_AHEAD := deg_to_rad(46.0)
const CORD_AWAY := 0.3
const OFF_SCARF := 1.55
const CLEAR := 0.05
const BEHIND_ROLL := 0.3
const HANGS_FOR := 0.25
const RIGHT_AT := deg_to_rad(15.0)
const LEFT_AT := deg_to_rad(-90.0)
const RESTS_AT := deg_to_rad(-45.0)
const TURN := RIGHT_AT - RESTS_AT
const WAY: Array[Array] = [
	[0.14, Vector3(0.03, 0.55, 0.25), Vector3(-0.9, -0.4, 0.2), Vector3(0.1, 0.2, 0.97), Vector3(0.9, 0.05, 0.2)],
	[0.32, Vector3(0.18, 0.43, 0.25), Vector3(-0.2, -0.78, 0.6), Vector3(0.0, 0.6, 0.78), Vector3(0.85, 0.05, 0.4)],
	[0.52, Vector3(0.38, 0.34, 0.1), Vector3(0.45, -0.88, 0.1), Vector3(0.1, 0.05, 1.0), Vector3(0.35, 0.2, 0.9)],
	[0.7, Vector3(0.32, 0.47, -0.18), Vector3(0.3, -0.35, -0.88), Vector3(-0.1, -0.93, 0.35), Vector3(0.4, 0.0, 0.9)],
	[0.85, Vector3(0.21, 0.51, -0.24), Vector3(0.05, 0.05, -1.0), Vector3(-1.0, 0.1, 0.0), Vector3(0.7, -0.2, 0.6)],
]
const REACHES: Array[Array] = [
	[0.0, Vector3(0.215, 0.4, -0.02), Vector3(0.05, -0.98, -0.2), Vector3(-1.0, 0.0, 0.0), Vector3(0.3, 0.0, 1.0)],
	[0.45, Vector3(0.3, 0.47, 0.12), Vector3(-0.05, -1.0, 0.0), Vector3(-0.6, 0.0, 0.8), Vector3(0.5, -0.15, 0.8)],
]
const HELD := Vector3(0.0, 0.57, -0.29)
const HELD_TILT := deg_to_rad(-32.0)
const ELBOW_DOWN := Vector3(0.65, -0.75, 0.1)

var seal: Node3D
var _slot: Node3D
var _rest: Transform3D
var _worn: Node3D
var _hands: SealHands
var _from := Transform3D.IDENTITY
var _torch: Node


static func begin(who: Player, slot: Node3D, rest: Transform3D) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act._slot = slot
	act._rest = rest
	act._clip = Animation.new()
	act._clip.length = LENGTH
	for beat: Array in [[&"grab", REACH_BACK], [&"touch", AT_SLOT], [&"home", HOME], [&"turn", GRIPPED], [&"locked", TURNED]]:
		act._clip.add_marker(beat[0], beat[1])
	act.clip_name = &"seal"
	act._in_talk = true
	act._yaw = who.yaw_toward(slot.global_position)
	act.time = -LEAD_IN
	who.add_child(act)
	act._set_out()
	return act


func _set_out() -> void:
	super()
	_pose.free()
	_pose = null
	_hands = SealHands.new()
	_hands.deepest = 0.05
	player.get_node(^"Armature/Skeleton3D").add_child(_hands)
	_worn = player.get_node(^"Armature/Skeleton3D/WornSeal")
	_torch = TorchAside.begin(player)


func _process(delta: float) -> void:
	if _part != Part.PLAY:
		return
	time += delta * pace
	if seal == null and time >= REACH_BACK:
		_take()
	if _worn.still_under and time >= OFF_SCARF:
		_worn.still_under = false
	_lead()
	while _part == Part.PLAY and not _beats.is_empty() and _beats[0][0] <= time:
		(_beats.pop_front()[1] as Callable).call()
	if _part == Part.PLAY and time >= LENGTH:
		_finish(true)


func _take() -> void:
	seal = _worn.disc.duplicate()
	add_child(seal)
	seal.global_transform = _worn.disc.global_transform
	_from = _near(seal.global_transform)
	_worn.still_under = true
	_worn.disc.hide()
	create_tween().tween_property(_worn, ^"cord", 0.0, CORD_AWAY)


func _near(place: Transform3D) -> Transform3D:
	return player.armature.global_transform.affine_inverse() * place


func _lead() -> void:
	var place: Transform3D = _worn.disc.global_transform if seal == null else _seal_place()
	if seal != null:
		seal.global_transform = place
	var size := place.basis.get_scale().x
	var own := place.basis.orthonormalized()
	var frame := own * Basis(Vector3.BACK, TURN * (1.0 - _turned_part()))
	var high: float = FACE - FRONT * (1.0 - _worn.THIN)
	var both := smoothstep(ROUND - 0.3, ROUND + 0.2, time)
	var off := smoothstep(TURNED, HANDS_OFF, time)
	var wheel := TURN * (_turned_part() - 0.5)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var pose := _gripped(place, own, size, LEFT_AT if i == 0 else RIGHT_AT)
		if i == 0:
			pose[0] += (pose[1] * 0.4 - pose[2]) * CLEAR * (1.0 - both)
		if i == 1 and time < REACH_BACK:
			pose = _reaching(pose)
		var flat := smoothstep(0.0, GOES_FOR, time - AT_SLOT - LETS_GO[i])
		if flat > 0.0:
			var spoke := (frame.x * side * cos(wheel) + frame.y * sin(wheel)) if i == 1 else (frame.x * side * cos(wheel) - frame.y * sin(wheel))
			pose = _between(pose, [place.origin + spoke * PALMS_APART * size + frame.z * high * size, frame.z, frame.y.rotated(frame.z, wheel * 0.5)], flat, (frame.x * side + frame.z) * CLEAR)
		_hands.palms[i] = pose[0] + pose[1] * 0.08 * off
		_hands.outs[i] = pose[1]
		_hands.fingers[i] = pose[2]
		_hands.bends[i] = _elbow() if i == 1 else Vector3(-ELBOW_DOWN.x, ELBOW_DOWN.y, ELBOW_DOWN.z)
		_hands.bends[i] *= Vector3(-1.0, 1.0, -1.0)
	var shapes := player.get_node(^"Armature/Skeleton3D/Hands")
	shapes.doing = &"seal"
	shapes.sides = {"l": _hand_shape(0), "r": _hand_shape(1)}
	_hands.share = smoothstep(0.0, HANGS_FOR, time) * (1.0 - smoothstep(TURNED + 0.1, LENGTH - 0.05, time))
	_hands.arms[0] = both
	_hands.rolls[1] = lerpf(1.0, BEHIND_ROLL, smoothstep(HANGS_FOR, REACH_BACK, time) * (1.0 - smoothstep(REACH_BACK + 0.5, ROUND, time)))
	_hands.steepest = lerpf(BEND_BACK, BEND_AHEAD, smoothstep(ROUND - 0.5, ROUND, time))
	_hands.twist = BACK_TWIST * smoothstep(0.0, REACH_BACK, time) * (1.0 - smoothstep(REACH_BACK + 0.25, ROUND, time))
	_hands.stride = LUNGE * smoothstep(ON_FACE - 0.1, HOME, time) * (1.0 - smoothstep(TURNED, LENGTH - 0.1, time))


## A palm on its way between two holds, each a place, the way off the seal and where the fingers point
func _between(from: Array, to: Array, part: float, clear: Vector3) -> Array:
	var turn := _palm_turn(from).slerp(_palm_turn(to), part)
	return [(from[0] as Vector3).lerp(to[0], part) + clear * sin(part * PI), turn * Vector3.BACK, turn * Vector3.UP]


func _palm_turn(pose: Array) -> Quaternion:
	var out: Vector3 = pose[1]
	var way: Vector3 = (pose[2] as Vector3).slide(out).normalized()
	return Basis(way.cross(out), way, out).get_rotation_quaternion()


func _gripped(place: Transform3D, own: Basis, size: float, at: float) -> Array:
	var inward := -own.x.rotated(own.z, at)
	var rim := place.origin - inward * RADIUS * size
	return [rim + inward * RIM_IN + own.z * RIM_UP, -inward * sin(HOLD) - own.z * cos(HOLD), inward * cos(HOLD) - own.z * sin(HOLD)]


func _hand_shape(i: int) -> StringName:
	var from := (REACH_BACK if i == 1 else ROUND + 0.15) - CLOSES_BEFORE
	if time > AT_SLOT + LETS_GO[i] + 0.08:
		return &"flat"
	return &"plate" if time > from else &"plate_open"


func _reaching(grab: Array) -> Array:
	var stops: Array[Array] = []
	var turn := player.armature.global_transform.orthonormalized()
	for stop in REACHES:
		stops.append([turn * (stop[1] as Vector3), turn.basis * -(stop[3] as Vector3), turn.basis * (stop[2] as Vector3).normalized()])
	var middle: float = REACHES[1][0]
	if time < middle:
		return _between(stops[0], stops[1], smoothstep(REACHES[0][0], middle, time), Vector3.ZERO)
	return _between(stops[1], grab, smoothstep(middle, REACH_BACK, time), Vector3.ZERO)


func _elbow() -> Vector3:
	if time < REACH_BACK:
		var middle: float = REACHES[1][0]
		var outward := (REACHES[0][4] as Vector3).lerp(REACHES[1][4], smoothstep(0.0, middle, time))
		return outward.lerp(WAY[0][4], smoothstep(middle, REACH_BACK, time))
	var part := smoothstep(REACH_BACK, ROUND, time)
	var last := WAY.size() - 1
	if part >= WAY[last][0]:
		return (WAY[last][4] as Vector3).lerp(ELBOW_DOWN, inverse_lerp(WAY[last][0], 1.0, part))
	for i in range(last, 0, -1):
		if part >= WAY[i - 1][0]:
			return (WAY[i - 1][4] as Vector3).lerp(WAY[i][4], smoothstep(WAY[i - 1][0], WAY[i][0], part))
	return WAY[0][4]


func _turned_part() -> float:
	return smoothstep(GRIPPED, TURNED, time)


func _seal_place() -> Transform3D:
	var slot := _slot.global_transform
	var size := Basis.from_scale(slot.basis.get_scale() * Vector3(1.0, 1.0, _worn.THIN))
	var facing := slot.basis.orthonormalized()
	var home := slot * _rest
	home.origin += facing.z * FRONT * (1.0 - _worn.THIN) * slot.basis.get_scale().z
	if time >= AT_SLOT:
		var push := 1.0 - smoothstep(WIND_UP, HOME, time)
		return Transform3D(facing * Basis(Vector3.BACK, -TURN * (1.0 - _turned_part())) * size, home.origin + facing.z * ON_LIP * push * push)
	var place := _round(smoothstep(REACH_BACK, ROUND, time))
	if time > LOOKED:
		var lip := _near(Transform3D(facing * Basis(Vector3.BACK, -TURN), home.origin + facing.z * ON_LIP))
		place = place.interpolate_with(Transform3D(lip.basis.orthonormalized(), lip.origin), smoothstep(LOOKED, AT_SLOT, time))
	var world := player.armature.global_transform * place
	return Transform3D(world.basis.orthonormalized() * size, world.origin)


func _round(part: float) -> Transform3D:
	var spots: Array[Vector3] = [_from.origin]
	var turns: Array[Quaternion] = [_from.basis.get_rotation_quaternion()]
	var times: Array[float] = [0.0]
	for stop in WAY:
		times.append(stop[0])
		spots.append(stop[1])
		var away: Vector3 = -(stop[2] as Vector3).normalized()
		var face := (stop[3] as Vector3).slide(away).normalized()
		turns.append((Basis(away, face.cross(away), face) * Basis(Vector3.BACK, -RIGHT_AT)).get_rotation_quaternion())
	times.append(1.0)
	spots.append(HELD)
	turns.append((Basis(Vector3.RIGHT, HELD_TILT) * Basis(Vector3.BACK, RESTS_AT - RIGHT_AT)).get_rotation_quaternion())
	var i := 0
	while i < times.size() - 2 and part > times[i + 1]:
		i += 1
	var before := maxi(i - 1, 0)
	var after := mini(i + 2, times.size() - 1)
	var share := inverse_lerp(times[i], times[i + 1], part)
	var gap := times[i + 1] - times[i]
	var spot := spots[i].cubic_interpolate_in_time(spots[i + 1], spots[before], spots[after], share, gap, times[before] - times[i], times[after] - times[i])
	var turn := turns[i].spherical_cubic_interpolate_in_time(turns[i + 1], turns[before], turns[after], share, gap, times[before] - times[i], times[after] - times[i])
	return Transform3D(Basis(turn.normalized()), spot)


func _finish(whole: bool) -> void:
	_part = Part.OVER
	_beats.clear()
	if is_instance_valid(seal):
		seal.queue_free()
	_worn.disc.show()
	_worn.still_under = false
	_worn.cord = 1.0
	_worn.visible = not whole and Inventory.count(_worn.ITEM) > 0
	player.stats.damaged.disconnect(_on_hurt)
	if is_instance_valid(_torch):
		_torch.put_back()
	_show_held(true)
	player.get_node(^"Armature/Skeleton3D/Hands").sides = {}
	ended.emit(whole)
	queue_free()


func _exit_tree() -> void:
	super()
	if is_instance_valid(_hands):
		_hands.queue_free()
