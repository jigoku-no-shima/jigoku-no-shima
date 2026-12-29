extends RefCounted

enum Doing {WALK, FACE, WORK}

const Cage := preload("res://characters/enemies/gozu/gozu_cage.gd")
const STAND := 1.31
const AIM := deg_to_rad(12.3)
const PACE := 1.5
const ARRIVED := 0.12
const TURN := 130.0
const TURNS_BELOW := 0.64
const FACE_TURN := 95.0
const HOLD_AT := 0.93
const LET_GO_AT := 2.25
const CHECK_CUES: Array[Array] = [[0.93, &"grip"], [1.1, &"shake"], [1.5, &"shake"], [1.95, &"shake"], [3.15, &"tug"], [3.47, &"tug"], [4.82, &"snort"]]
const COUNT_CUES: Array[Array] = [[3.92, &"thump"]]
const RAP_CUES: Array[Array] = [[0.96, &"knock"], [1.68, &"knock"], [3.34, &"snort"]]
const RAP_STOP := 1
const KNOCK := Vector3(-1.5, 0.0, -0.5)

var stop := 0
var doing := Doing.FACE
var clip: StringName = &""

var _boss: GozuBoss
var _stops: Array[Dictionary] = []
var _count_yaw := 0.0
var _counting := false
var _time := 0.0
var _cues: Array[Array] = []
var _grip: Vector3

func _init(boss: GozuBoss) -> void:
	_boss = boss
	var round: Array[Node3D] = [boss.lock_cage]
	for cage in boss.cages:
		if cage != boss.lock_cage:
			round.append(cage)
	for cage in round:
		var out := cage.global_basis.z if cage != boss.lock_cage else boss.global_position - cage.global_position
		out = (out * Vector3(1.0, 0.0, 1.0)).normalized()
		var at := cage.global_position + out * STAND
		_stops.append({"cage": cage, "at": at, "yaw": atan2(out.x, out.z) - AIM})
	var others := Vector3.ZERO
	for i in _stops.size() - 1:
		others += ((_stops[i]["cage"] as Node3D).global_position - (_stops[-1]["at"] as Vector3)).normalized()
	_count_yaw = atan2(-others.x, -others.z) if _stops.size() > 1 else float(_stops[0]["yaw"]) + PI

func start_over() -> void:
	halt()
	stop = 0
	_counting = false
	doing = Doing.FACE

func halt() -> void:
	for at in _stops:
		(at["cage"] as Cage).let_go()
	_scare(null)

func first_yaw() -> float:
	return _stops[0]["yaw"]

func step(delta: float) -> void:
	match doing:
		Doing.WALK:
			_walk(delta)
		Doing.FACE:
			_face(delta)
		Doing.WORK:
			_work(delta)
	_boss.move_and_slide()

func _walk(delta: float) -> void:
	var goal: Vector3 = _stops[stop]["at"]
	var gap := _boss.horizontal_distance_to(goal)
	if gap <= ARRIVED:
		doing = Doing.FACE
		return
	var point := _boss.way_round(goal)
	_boss.turn_toward(point, TURN, delta)
	var ahead := -_boss.global_basis.z
	var way := ((point - _boss.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	var straight := maxf(ahead.dot(way), 0.0)
	var speed := 0.0 if straight < TURNS_BELOW else PACE * straight * straight * clampf(gap / 0.7, 0.35, 1.0)
	var into := ahead if gap > 0.5 else way
	_boss.velocity.x = into.x * speed
	_boss.velocity.z = into.z * speed
	if straight < TURNS_BELOW:
		_play(&"idle", 0.25, 1.0)
		return
	_play(&"walk", 0.25, maxf(snappedf(speed / _boss.walk_feet_speed, 0.1), 0.7))

func _face(delta: float) -> void:
	_boss.velocity.x = 0.0
	_boss.velocity.z = 0.0
	var yaw: float = _count_yaw if _counting else _stops[stop]["yaw"]
	var off := angle_difference(_boss.rotation.y, yaw)
	if absf(off) > 0.04:
		_boss.rotation.y = rotate_toward(_boss.rotation.y, yaw, deg_to_rad(FACE_TURN) * delta * clampf(absf(off) / 0.4, 0.3, 1.0))
		_play(&"idle", 0.25, 1.0)
		return
	doing = Doing.WORK
	_time = 0.0
	var raps := stop == RAP_STOP
	_cues = (COUNT_CUES if _counting else RAP_CUES if raps else CHECK_CUES).duplicate()
	_play(&"count" if _counting else &"rap" if raps else &"check", 0.25, 1.0)

func linger(delta: float) -> void:
	if doing == Doing.WORK and _time < _boss.anim_player.get_animation(clip).length - 0.35:
		_use_hands(delta)
	else:
		_play(&"idle", 0.35, 1.0)

func _use_hands(delta: float) -> void:
	_time += delta
	var cage := _stops[stop]["cage"] as Cage
	while not _cues.is_empty() and _time >= _cues[0][0]:
		_cue(_cues.pop_front()[1], cage)
	if not _counting:
		_scare(cage if _time > 0.5 and _time < 5.4 else null)
		if clip != &"check":
			return
		if _time >= HOLD_AT and _time < LET_GO_AT:
			cage.pull(_boss.left_palm() - _grip)
		elif _time >= LET_GO_AT:
			cage.let_go()

func _work(delta: float) -> void:
	_boss.velocity.x = 0.0
	_boss.velocity.z = 0.0
	_use_hands(delta)
	if _time < _boss.anim_player.get_animation(clip).length:
		return
	_scare(null)
	if not _counting and stop == _stops.size() - 1:
		_counting = true
		doing = Doing.FACE
		return
	_counting = false
	stop = (stop + 1) % _stops.size()
	doing = Doing.WALK

func _cue(what: StringName, cage: Cage) -> void:
	match what:
		&"grip":
			_grip = _boss.left_palm()
			_boss.play_soft(_boss.chain_sound, -10.0)
		&"shake":
			_boss.play_soft(_boss.chain_sound, -3.0)
			_boss.play_soft(_boss.creak_sound, -8.0)
		&"knock":
			_boss.play_soft(_boss.knock_sound, -5.0)
			_boss.play_soft(_boss.chain_sound, -9.0)
			cage.jolt(_boss.global_basis * KNOCK)
		&"tug":
			_boss.play_soft(_boss.lock_sound, -4.0)
			cage.jolt((_boss.global_position - cage.global_position) * Vector3(0.5, 0.0, 0.5))
		&"snort":
			_boss.snort()
		&"thump":
			_boss.play_soft(_boss.thump_sound, -4.0)
			GozuBoss.dust(_boss.get_parent(), _boss.global_transform * Vector3(0.75, 0.0, -1.35), 0.35, 0.0, 0.6)

func _scare(at: Node3D) -> void:
	for place in _stops:
		var spirit: Node3D = _boss.look.spirit_in(place["cage"])
		if spirit != null:
			spirit.scared_of = _boss if place["cage"] == at else null

func _play(wanted: StringName, blend: float, speed: float) -> void:
	if clip == wanted and _boss.anim_player.current_animation == wanted and is_equal_approx(_boss.anim_player.get_playing_speed(), speed):
		return
	clip = wanted
	_boss.play_own(wanted, blend, speed)
