## The giant's last scene: he staggers back two steps, rears up and topples flat on his belly,
## his tongue pops out, flies up curling and slaps into the hero's hands, then he melts into his slime
extends BossEnding

const Fx := preload("res://characters/enemies/akaname_giant/giant_fx.gd")
const TONGUE := preload("res://characters/enemies/akaname_giant/tongue_item.glb")
const STEP := preload("res://assets/sfx/enemies/akaname_giant/slam_2.wav")
const TOPPLE := preload("res://assets/sfx/enemies/akaname_giant/fall_1.wav")
const FALL := preload("res://assets/sfx/enemies/akaname_giant/slam_1.wav")
const POP := preload("res://assets/sfx/enemies/akaname_giant/whip_2.wav")
const SLAP := preload("res://assets/sfx/enemies/akaname/lick_2.wav")
const WET := preload("res://assets/sfx/player/splash_2.wav")
const PACE := 0.9
const RISES := 0.6
const WIDER: Array[float] = [1.8, -1.8, 2.2, -2.2]
const STEPS: Array[float] = [0.25, 1.1]
const STEP_LONG := 0.3
const STEP_FAR := 0.3
const REARS := 1.05
const FALLS := 1.65
const DOWN := 1.94
const TONGUE_SIZE := 2.1
const BONES := 25
const BONE_GAP := 0.0171644
const REST: Array[float] = [0.180, 0.128, 0.013, -0.146, -0.288, -0.371, -0.391, -0.358, -0.276, -0.165, -0.055, 0.063, 0.238, 0.495, 0.807, 1.145, 1.500, 1.872, 2.265, 2.684, 3.134, 3.618, 4.117, 4.569, 4.884]
const REST_MIDDLE := Vector3(0.0094, 0.0365, 0.0)
const HELD_BONE := 9
const AIR_ROUNDS := 1.25
const LAG := 0.1
const PEEL := 0.4
const SHRINK := 0.45
const THICK := 1.9
const HALF_THICK := 0.013
const SPEED_UP := 0.25
const CLEAR_OF_FACE := 0.5
const MELTS_FROM := 4.45
const SEEN_FROM := 5.05
const SLUMPS := 5.45


class TongueEnd extends SkeletonModifier3D:
	var gone := false
	var line: Array[Transform3D] = []


	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		var bone := skeleton.find_bone(&"tongue01")
		if gone:
			skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
			return
		line.clear()
		while bone >= 0:
			line.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone))
			var next := skeleton.get_bone_children(bone)
			if next.is_empty():
				line.append(line[-1].translated_local(Vector3.UP * skeleton.get_bone_rest(bone).origin.y))
			bone = next[0] if not next.is_empty() else -1


var _yaw := 0.0
var _middle := Vector3.ZERO
var _tongue_end: TongueEnd
var _bones: Skeleton3D
var _from := Vector3.ZERO
var _peel: Array[Quaternion] = []
var _long := 0.0
var _pool := Vector3.ZERO
var _melt_side := 1.0


func _init() -> void:
	length = 8.0
	stand = 4.4
	rip_at = 2.6
	cut_at = 3.25
	top_at = 3.35
	catch_at = 3.9
	glow = Color(1.0, 0.6, 0.62)


func _prepare() -> void:
	var giant := boss as AkanameGiant
	giant.keep_moving(true)
	giant.pose.rest()
	_yaw = boss.rotation.y
	_middle = boss.global_position
	_tongue_end = TongueEnd.new()
	_skeleton().add_child(_tongue_end)
	boss.play_anim(&"death", RISES, PACE)
	for step in STEPS:
		at(step + STEP_LONG, _plant)
	at(FALLS, sound.bind(TOPPLE, _middle, -2.0))
	at(1.0, lower_wall)
	at(DOWN, _hit_ground)
	at(rip_at, _pop)
	at(MELTS_FROM, _melt)
	at(SLUMPS, _slump)
	var drool: GPUParticles3D = giant.get_node(^"Mouth/Drool")
	drool.emitting = false
	drool.process_mode = Node.PROCESS_MODE_ALWAYS
	giant.slime.process_mode = Node.PROCESS_MODE_ALWAYS


func _show(moment: float) -> void:
	boss.global_position = _stood(moment)


func _stood(moment: float) -> Vector3:
	var gone := 0.0
	for step in STEPS:
		gone += STEP_FAR * smoothstep(step, step + STEP_LONG, moment)
	return _middle - way * gone


func _plant() -> void:
	sound(STEP, boss.global_position, -7.0, 1.25)
	cutscene.shake(0.05, 0.2)
	Fx.thud(boss.get_parent(), boss.global_position - way * 0.3, 0.5, 0.0, 0.35).process_mode = Node.PROCESS_MODE_ALWAYS


func _hit_ground() -> void:
	sound(FALL, boss.global_position, 2.0)
	cutscene.shake(0.16, 0.6)
	Fx.thud(boss.get_parent(), boss.global_position + way * 0.8, 1.7, 0.0, 0.8).process_mode = Node.PROCESS_MODE_ALWAYS


func _pop() -> void:
	_take_line()
	sound(POP, _item_start(), 2.0, 1.2)
	sound(WET, _item_start(), 0.0, 1.2)
	_tongue_end.gone = true


func _melt() -> void:
	var puddle := (boss as AkanameGiant).melt()
	puddle.process_mode = Node.PROCESS_MODE_ALWAYS
	_pool = puddle.global_position
	_melt_side = _free_side(func(side: float) -> Array:
		_melt_side = side
		return [_pool + Vector3.UP * 0.8, _melt_view(SEEN_FROM).origin, _melt_view(length).origin])


func _slump() -> void:
	sound(FALL, _pool, -6.0, 0.6)
	sound(WET, _pool, 0.0, 0.6)
	cutscene.shake(0.05, 0.6)


func _take_line() -> void:
	var line := _tongue_end.line
	if line.is_empty():
		return
	var turn := (_facing() * _item_turn(rip_at)).get_rotation_quaternion().inverse()
	var top := signf(line[line.size() / 2].basis.z.y)
	_from = Vector3.ZERO
	for bone in line:
		_from += bone.origin / line.size()
	_long = 0.0
	for i in line.size() - 1:
		_long += line[i].origin.distance_to(line[i + 1].origin)
	var before := Quaternion.IDENTITY
	for i in BONES:
		var along := float(i) / (BONES - 1) * (line.size() - 1)
		var part := mini(int(along), line.size() - 2)
		var laid := line[part].basis.get_rotation_quaternion().slerp(line[part + 1].basis.get_rotation_quaternion(), along - part)
		var side := Basis(laid).x * (top if top != 0.0 else 1.0)
		var way_on := Basis(laid).y
		var left := _bend(i, rip_at).inverse() * turn * Basis(way_on.cross(side), way_on, side).get_rotation_quaternion()
		if left.dot(before) < 0.0:
			left = -left
		before = left
		_peel.append(left)


func _facing() -> Basis:
	return Basis(Vector3.UP, player.armature.global_rotation.y + PI)


func _skeleton() -> Skeleton3D:
	return (boss as AkanameGiant).tongue.get_skeleton()


func _make_item() -> Node3D:
	var tongue: Node3D = TONGUE.instantiate()
	_bones = tongue.find_children("*", "Skeleton3D", true, false)[0]
	return tongue


func _feel_item() -> void:
	time = length
	_shape_tongue()
	time = 0.0
	for i in 2:
		_under[i] = INF
		for bone in BONES:
			var spot := _bones.get_bone_pose_position(bone)
			if absf(spot.x - CatchAct.PALMS_APART * (1.0 if i == 0 else -1.0)) < PALM_WIDE:
				_under[i] = minf(_under[i], spot.y - HALF_THICK * TONGUE_SIZE)


func _item_start() -> Vector3:
	if _long > 0.0:
		return _from
	return _skeleton().global_transform * _skeleton().get_bone_global_pose(_skeleton().find_bone(&"tongue03")).origin


func item_place(moment: float) -> Vector3:
	if moment <= rip_at or moment >= top_at:
		return super(moment)
	var part := (moment - rip_at) / (top_at - rip_at)
	var eased := part * part / (2.0 * SPEED_UP) if part < SPEED_UP else part - SPEED_UP / 2.0
	var clear := pow(sin(PI * pow(part, 0.7)), 2.0) * CLEAR_OF_FACE
	return super(lerpf(rip_at, top_at, eased / (1.0 - SPEED_UP / 2.0))) + way * clear


func _item_turn(moment: float) -> Basis:
	return Basis(Vector3.UP, 0.7 * _side * sin(PI * _flown(moment)))


func _flown(moment: float) -> float:
	return clampf((moment - rip_at) / (catch_at - rip_at), 0.0, 1.0)


func _bend(bone: int, moment: float) -> Quaternion:
	var part := float(bone) / (BONES - 1)
	var flown := _flown(moment)
	var off := float(bone - HELD_BONE) / BONES
	var since := maxf(moment - catch_at - 0.08 * absf(off), 0.0)
	var flop := exp(-4.5 * since) * (0.9 * sin(13.0 * since) - 0.5 * cos(13.0 * since)) * smoothstep(top_at, catch_at, moment)
	var angle := REST[bone] * smoothstep(rip_at, top_at, moment)
	angle += TAU * AIR_ROUNDS * pow(1.0 - _flown(moment - LAG * part), 1.5)
	angle += 0.5 * sin(TAU * 0.9 * part - 8.0 * (moment - rip_at)) * pow(sin(PI * flown), 2.0)
	angle -= 1.5 * off * flop
	return Quaternion(Vector3.BACK, angle - PI / 2.0)


func _move_item() -> void:
	super()
	if is_instance_valid(item) and time >= rip_at:
		_shape_tongue()


func _shape_tongue() -> void:
	var shrunk := 1.0 - pow(1.0 - clampf((time - rip_at) / SHRINK, 0.0, 1.0), 3.0) if _long > 0.0 else 1.0
	var gap := lerpf(_long / (BONES - 1) / _item_size(time), BONE_GAP * TONGUE_SIZE, shrunk)
	var turns: Array[Quaternion] = []
	for i in BONES:
		var turn := _bend(i, time)
		if not _peel.is_empty():
			var free := smoothstep(0.0, 1.0, (time - rip_at - LAG * i / (BONES - 1)) / PEEL)
			turn *= _peel[i].slerpni(Quaternion.IDENTITY, free)
		turns.append(turn)
	var points := _run_along(turns, gap)
	var rest: Array[Quaternion] = []
	for i in BONES:
		rest.append(Quaternion(Vector3.BACK, REST[i] - PI / 2.0))
	var held := _run_along(rest, BONE_GAP * TONGUE_SIZE)[HELD_BONE] - points[HELD_BONE]
	var shift := REST_MIDDLE.lerp(REST_MIDDLE + held, smoothstep(catch_at - 0.2, catch_at, time))
	var wide := Vector3(TONGUE_SIZE * lerpf(THICK, 1.0, shrunk), gap / BONE_GAP, TONGUE_SIZE)
	for i in BONES:
		var pose := Transform3D(Basis(turns[i]) * Basis.from_scale(wide), points[i] + shift)
		_bones.set_bone_pose(i, pose * Transform3D(Basis.IDENTITY, Vector3.DOWN * BONE_GAP * i) * _bones.get_bone_rest(i))


func _run_along(turns: Array[Quaternion], gap: float) -> PackedVector3Array:
	var points: PackedVector3Array = [Vector3.ZERO]
	var middle := Vector3.ZERO
	for i in range(1, BONES):
		points.append(points[-1] + (turns[i - 1] * Vector3.UP + turns[i] * Vector3.UP) * gap * 0.5)
		middle += points[-1] / BONES
	for i in BONES:
		points[i] -= middle
	return points


func _caught() -> void:
	super()
	sound(SLAP, _item_rest(), 4.0, 0.8)
	sound(WET, _item_rest(), 0.0, 1.5)


## Also looks from beside and behind him, but never from outside the fence
func _free_side(points: Callable) -> float:
	var best := SIDES[0]
	var most := -1.0
	for side: float in SIDES + WIDER:
		var spots: Array = points.call(side)
		var free := 1.0
		for i in range(1, spots.size()):
			free = minf(free, _free_share(spots[0], spots[i]) if _inside_wall(spots[i]) else 0.0)
		if free >= 1.0:
			return side
		if free > most:
			most = free
			best = side
	return best


func _boss_view(moment: float) -> Transform3D:
	var here := _middle if _middle != Vector3.ZERO else boss.global_position
	var out := way.rotated(Vector3.UP, _side)
	var k := smoothstep(0.0, cut_at, moment)
	var eye := here + out * lerpf(5.6, 4.6, k) + Vector3.UP * lerpf(1.5, 1.0, k)
	var tall := 1.3 + 0.8 * smoothstep(REARS, REARS + 0.35, moment)
	var aim := here + Vector3.UP * lerpf(tall, 0.7, smoothstep(FALLS, DOWN + 0.12, moment))
	if moment > rip_at:
		aim = aim.lerp(item_place(moment), smoothstep(rip_at, rip_at + 0.32, moment) * 0.85)
	return Transform3D(Basis.IDENTITY, eye).looking_at(aim)


func _hero_view(moment: float) -> Transform3D:
	return super(moment) if time < SEEN_FROM else _melt_view(moment)


func _melt_view(moment: float) -> Transform3D:
	var near := smoothstep(SEEN_FROM, length - HOME, moment)
	var out := way.rotated(Vector3.UP, _melt_side * 1.6)
	var eye := _pool + out * lerpf(5.4, 3.8, near) + Vector3.UP * lerpf(1.5, 1.3, near)
	var aim := _pool + way * lerpf(0.2, 0.8, near) + Vector3.UP * lerpf(0.55, 0.1, near)
	return Transform3D(Basis.IDENTITY, eye).looking_at(aim)


func _boss_lens(moment: float) -> float:
	return lerpf(54.0, 38.0, smoothstep(DOWN, cut_at, moment))


func _end_pose() -> void:
	boss.global_position = _stood(length)
	boss.rotation.y = _yaw
	_tongue_end.gone = true
	boss.play_anim(&"death", 0.0)
	boss.anim_player.seek(boss.anim_player.current_animation_length, true)


func _let_go() -> void:
	var giant := boss as AkanameGiant
	giant.keep_moving(false)
	giant.slime.process_mode = Node.PROCESS_MODE_INHERIT
	giant.melt().process_mode = Node.PROCESS_MODE_INHERIT
