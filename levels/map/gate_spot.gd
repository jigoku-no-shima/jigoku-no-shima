extends StaticBody3D

const WaterFx := preload("res://systems/combat/water_fx.gd")
const FloodRide := preload("res://levels/map/flood_ride.gd")
const PIECES := preload("res://assets/bathhouse/water_gate_pieces.glb")
const MalletSpot := preload("res://levels/map/mallet_spot.gd")
const DROP := preload("res://levels/map/water_drop.tres")
const MISSION := &"foul_water"
const MALLET := &"wooden_mallet"
const JAMMED_TEXT := "The boards are jammed tight. The big mallet in the changing room could break them."
const STAND := Vector2(-1.95, 1.3)
const STRIKE_AT := Vector2(-1.32, 0.5)
const FRAME := Vector2(2.4, 0.95)
const AROUND := Vector2(2.75, 1.25)
const ARRIVED := 0.12
const WALK_LIMIT := 7.0
const STUCK_SECONDS := 0.6
const STUCK_SPEED := 0.4
const TURN_SPEED := 9.0
const TURN_SECONDS := 0.35
const READY_SECONDS := 0.3
const BREATH_SECONDS := 0.45
const SHUDDER_SECONDS := 0.4
const SHUDDER := 0.07
const LEAN := 0.09
const LEAN_SECONDS := 1.6
const BEND := 0.34
const BEND_SECONDS := 0.55
const STILL_SECONDS := 0.08
const RUN_SECONDS := 2.0
const REST_SECONDS := 0.9
const CROSS_SECONDS := 0.5
const LENS_IN := 0.6
const GATE_FOV := 42.0
const CHASE_FOV := 64.0
const FIELD_FOV := 60.0
const CAMERA_SMOOTH := 3.0
const WATCH_SECONDS := 0.4
const TURN_AWAY_SECONDS := 1.7
const CHASE_FROM := 15.0
const CHASE_BEHIND := 3.6
const CHASE_AHEAD := 2.6
const CHASE_LAG := 5.4
const FIELD_BLEND := 1.6
const FIELD_LEAD := 1.05
const HEIGHTS: Array[Vector2] = [Vector2(0.0, 2.9), Vector2(74.0, 2.9), Vector2(82.0, 3.3), Vector2(97.0, 3.3), Vector2(105.0, 5.4), Vector2(111.0, 6.7), Vector2(120.0, 6.3), Vector2(134.0, 5.0), Vector2(146.0, 3.2), Vector2(200.0, 3.2), Vector2(212.0, 5.0)]
const PACE: Array[Vector2] = [Vector2(0.0, 8.0), Vector2(12.0, 13.5), Vector2(28.0, 21.0), Vector2(101.0, 42.0), Vector2(134.0, 22.0), Vector2(218.0, 13.0)]
const PACE_CHANGE := 80.0
const BRIDGE_PACE := 6.0
const BREATH_AHEAD := 26.0
const LIP_ACROSS: Array[float] = [-0.65, 0.0, 0.65]
const ROCK_REACH := 2.4
const FOAM_ACROSS: Array[float] = [-1.35, -0.7, 0.0, 0.7, 1.35]
const BEND_TURN := 0.32
const BEND_GAP := 7.0
const RUSH_AGAIN := 9.0
const LENS_PIECES: Array[String] = ["Top2", "Stave2", "Splinter4"]
const LENS_SECONDS := 0.62
const LENS_MISS := 0.42
const JET_SECONDS := 9.0
const CALM_SECONDS := 16.0
const LEAKS: Array[Vector3] = [Vector3(-0.65, 0.5, 0.12), Vector3(0.22, 0.85, 0.12), Vector3(0.64, 0.25, 0.12)]
const SPRAY := Color(0.62, 0.7, 0.68)
const DROPS_SHARE := 0.6
const DROP_SIZES := Vector2(0.4, 2.0)
const DROP_SOLID := 0.65
const MIST_BEHIND := 0.6
const MIST_SOLID := 0.4
const MIST_AT_NIGHT := Color(0.2, 0.26, 0.42)
const MIST_BY_DAY := Color(1.0, 1.0, 1.0, 0.45)
const MIST_WIDER := 1.35
const DUST_BY_DAY := Color(0.66, 0.56, 0.46)
const DUST_AT_NIGHT := Color(0.12, 0.13, 0.17)
const FLOAT_SECONDS := 5.0
const FLOAT_SPEED := 1.5
const SHAKE := 0.07
const BRIDGE_SHEET := 1.3

@export var spot_id: StringName = &"water_gate"
@export var interact_prompt: String = "Press {key} to break the gate"
@export var fields: Node3D
@export var gate_shot: Marker3D
@export var film_way: Path3D
@export var film_look: Path3D
@export var bridges: Array[Node3D] = []
@export var animals: Array[AnimalSpot] = []
@export var stones: Node3D

@export_group("Sound")
@export var crack_sound: AudioStream
@export var break_sound: AudioStream
@export var rush_sound: AudioStream
@export var fill_sound: AudioStream

var _breaking := false
var _foam: Array[GPUParticles3D] = []
var _mists: Array[GPUParticles3D] = []
var _leaks: Array[GPUParticles3D] = []
var _ride: Node3D
var _rush: AudioStreamPlayer
var _player: Player
var _way: Array[Vector3] = []
var _walked := 0.0
var _marks: Array[Dictionary] = []
var _times := PackedFloat32Array()
var _flow: Tween
var _sheets: Array[Node3D] = []
var _eye_reach := CHASE_FROM
var _arrive_at := 0.0
var _in_fields := 0.0
var _stuck := 0.0
var _last := Vector3.ZERO
var _turned := 0.0
var _film_line: Tween
var _swing: Tween
var _jolts: Array[Tween] = []
var _calm: Tween
var _filming := false
var _shot_time := 0.0
var _burst_at := 0.0
var _broken := false
var _staged := false
var _eye_fov := 75.0
var _pieces: Array[Node3D] = []
var _bursts: Array[GPUParticles3D] = []
var _churn: GPUParticles3D


func _ready() -> void:
	add_to_group(&"mission_spot")
	add_to_group(&"warm_up")
	set_process(false)
	set_physics_process(false)


func warm_up(warmup: Node3D) -> void:
	warmup.show_hidden(fields.water_gate)
	warmup.show_hidden(fields)
	for course: Path3D in fields.courses:
		warmup.show_hidden(course)
	warmup.add_child(PIECES.instantiate())
	var ride := FloodRide.new()
	warmup.add_child(ride)
	ride.set_process(false)


func _process(delta: float) -> void:
	if _filming:
		_shot_time += delta
		_eye_reach = maxf(CHASE_FROM, lerpf(_eye_reach, fields.reach() - CHASE_BEHIND, 1.0 - exp(-CHASE_LAG * delta)))
		if _in_fields > 0.0 or fields.reach() >= fields.length() - 0.1:
			_in_fields += delta
		_aim_camera()
		if _broken:
			_face((fields.front_point() - _player.global_position) * Vector3(1.0, 0.0, 1.0), delta * 0.5)
	if _foam.is_empty():
		return
	var reach: float = fields.reach()
	var at: Vector3 = fields.point_at(reach - 0.35)
	var across := _across(reach)
	var hidden: bool = fields.is_underground(reach) or is_covered(reach)
	for i in _foam.size():
		_foam[i].global_position = at + across * FOAM_ACROSS[i] + Vector3.UP * 0.45
		_foam[i].emitting = not hidden
	for i in _mists.size():
		_mists[i].global_position = at - _downhill(reach) * MIST_BEHIND + across * LIP_ACROSS[i] + Vector3.UP * 0.4
		_mists[i].emitting = not hidden
	while not _marks.is_empty() and reach > float(_marks[0]["at"]):
		_meet(_marks.pop_front())


func _across(reach: float) -> Vector3:
	var way: Vector3 = fields.point_at(reach + 0.4) - fields.point_at(maxf(reach - 0.4, 0.0))
	return Vector3(-way.z, 0.0, way.x).normalized()


func _downhill(reach: float) -> Vector3:
	return (fields.point_at(reach + 0.4) - fields.point_at(maxf(reach - 0.4, 0.0))).normalized()


func _road() -> Vector2:
	var covers: Vector4 = (fields.courses[0].get_node(^"Water") as GeometryInstance3D).get_instance_shader_parameter(&"covers")
	return Vector2(covers.z, covers.w)


func is_covered(reach: float) -> bool:
	var road := _road()
	return reach > road.x and reach < road.y


func _meet(mark: Dictionary) -> void:
	var reach: float = mark["at"]
	var across := _across(reach)
	var ahead := _downhill(reach)
	var at: Vector3 = fields.point_at(reach)
	var side: float = mark.get("side", 0.0)
	match mark["kind"]:
		&"rock":
			_burst(_spray(SPRAY, 120, 0.85, (Vector3.UP - across * side * 0.3 + ahead * 0.25).normalized(), 34.0, Vector2(1.6, 5.0), 0.35, 0.65), at + across * side * 1.1 + Vector3.UP * 0.25)
			_burst(_mist(0.7, 7), at + across * side * 1.1 + Vector3.UP * 0.2)
		&"bend":
			_burst(_spray(SPRAY, 90, 0.8, (Vector3.UP + across * side * 0.25 + ahead * 0.5).normalized(), 26.0, Vector2(1.4, 4.2), 0.55, 0.6), at + across * side * 0.75 + Vector3.UP * 0.3)
		&"bridge":
			_slam(at, across, ahead, 1.0)
			_wash_over(mark["node"], at, ahead)
		&"wall":
			_slam(at, across, ahead, 0.75)
		&"mouth":
			_burst(_spray(SPRAY, 260, 0.9, (ahead + Vector3.UP * 0.45).normalized(), 24.0, Vector2(3.0, 8.5), 0.6, 0.7), at + Vector3.UP * 0.25)
			_burst(_mist(1.1, 10), at + Vector3.UP * 0.3)
		&"breath":
			var out: float = fields.start_of(1) + 3.4
			_burst(_spray(SPRAY, 260, 1.1, (_downhill(out) * 0.6 + Vector3.UP).normalized(), 24.0, Vector2(3.5, 8.5), 0.6, 0.9), fields.point_at(out) + Vector3.UP * 0.2)
			_burst(_mist(2.0, 14), fields.point_at(out) + Vector3.UP * 0.9)
		&"wheel":
			_slam(at, across, ahead, 0.7)


func _slam(at: Vector3, across: Vector3, ahead: Vector3, power: float) -> void:
	for side: float in [-0.8, 0.0, 0.8]:
		_burst(_spray(SPRAY, int(150 * power), 1.0, (Vector3.UP - ahead * 0.35 + across * side * 0.45).normalized(), 24.0, Vector2(2.0, 6.4) * sqrt(power), 0.4, 0.75), at + across * side + Vector3.UP * 0.25)
	_burst(_mist(1.2 * power, 12), at + Vector3.UP * 0.4)
	if _cutscene() != null:
		_cutscene().shake(SHAKE * 0.6 * power, 0.35)


func _wash_over(bridge: Node3D, at: Vector3, ahead: Vector3) -> void:
	var jet := fields.water_gate.get_node(^"Jet").duplicate() as Node3D
	jet.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(jet)
	jet.global_transform = Transform3D(Basis.looking_at(-ahead * Vector3(1.0, 0.0, 1.0)), at - ahead * 0.1 + Vector3.UP * 0.02)
	_sheets.append(jet)
	var wash := jet.create_tween()
	wash.tween_method(_power.bind(jet), 0.0, 0.62, 0.14).set_ease(Tween.EASE_OUT)
	wash.tween_method(_power.bind(jet), 0.62, 0.0, BRIDGE_SHEET).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	wash.tween_callback(jet.queue_free)
	var model := bridge.get_node(^"Model") as Node3D
	var jolt := model.create_tween()
	_jolts.append(jolt)
	model.process_mode = Node.PROCESS_MODE_ALWAYS
	jolt.tween_method(_jolt.bind(model), 1.0, 0.0, 0.7)
	jolt.tween_callback(model.set_process_mode.bind(Node.PROCESS_MODE_INHERIT))


func _jolt(left: float, model: Node3D) -> void:
	model.position.y = 0.06 * left * absf(sin(left * 14.0))
	model.rotation.x = 0.03 * left * sin(left * 17.0)


func _list_marks() -> void:
	_marks.clear()
	for index in fields.courses.size():
		var course: Path3D = fields.courses[index]
		var start: float = fields.start_of(index)
		var length := course.curve.get_baked_length()
		for stone: Node in stones.get_children():
			var is_bridge := stone is Node3D and bridges.has(stone as Node3D)
			if not is_bridge and not String(stone.name).begins_with("Rock"):
				continue
			var local := course.to_local((stone as Node3D).global_position)
			var along := course.curve.get_closest_offset(local)
			var gap := (local - course.curve.sample_baked(along)) * Vector3(1.0, 0.0, 1.0)
			if along < 3.0 or along > length - 1.0 or gap.length() > ROCK_REACH:
				continue
			var side := signf(gap.dot(_across(start + along)))
			_marks.append({"at": start + along - (0.8 if is_bridge else 0.3), "kind": &"bridge" if is_bridge else &"rock", "side": side, "node": stone})
		var last := -BEND_GAP
		var run := 4.0
		while run < length - 4.0:
			var turn := _downhill(start + run - 2.0).signed_angle_to(_downhill(start + run + 2.0), Vector3.UP)
			if absf(turn) > BEND_TURN and run - last > BEND_GAP:
				_marks.append({"at": start + run + 1.0, "kind": &"bend", "side": signf(turn)})
				last = run
			run += 0.5
	var road := _road()
	_marks.append({"at": road.x - 0.4, "kind": &"wall"})
	_marks.append({"at": road.y + 0.2, "kind": &"mouth"})
	_marks.append({"at": fields.start_of(1) - fields.tunnel_length() - 3.2, "kind": &"wall"})
	_marks.append({"at": fields.start_of(1) + 3.4, "kind": &"mouth"})
	_marks.append({"at": fields.start_of(1) - BREATH_AHEAD, "kind": &"breath"})
	_marks.append({"at": fields.wheel_reach(), "kind": &"wheel"})
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return float(mark["at"]) > fields.GATE_REACH and (mark["kind"] != &"bend" or not is_covered(mark["at"])))
	_marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


func _plan_run() -> void:
	_times.clear()
	var reach: float = fields.GATE_REACH
	var pace := PACE[0].y
	while reach < fields.length():
		_times.append(reach)
		var wanted := PACE[0].y
		for step in PACE:
			if reach >= step.x:
				wanted = step.y
		for mark in _marks:
			if mark["kind"] == &"bridge" and reach > float(mark["at"]) - 0.6 and reach < float(mark["at"]) + 1.6:
				wanted = BRIDGE_PACE
				pace = minf(pace, 8.0)
		pace = move_toward(pace, wanted, PACE_CHANGE / 60.0 * (3.0 if wanted < pace else 1.0) * 0.6)
		reach += pace / 60.0


func _run_seconds() -> float:
	return _times.size() / 60.0


func _advance(seconds: float) -> void:
	var step := seconds * 60.0
	var low := mini(int(step), _times.size() - 1)
	var next: float = _times[low + 1] if low + 1 < _times.size() else fields.length()
	fields.run_to(lerpf(_times[low], next, clampf(step - low, 0.0, 1.0)))


func _aim_camera() -> void:
	var cutscene := _cutscene()
	if cutscene == null:
		return
	var shot := gate_shot.global_transform
	shot.origin += -shot.basis.z * 0.3 * minf(_shot_time, 1.5)
	var fov := lerpf(_eye_fov, GATE_FOV, smoothstep(0.0, LENS_IN, _shot_time))
	var turned := smoothstep(0.0, 1.0, (_shot_time - _burst_at - WATCH_SECONDS) / TURN_AWAY_SECONDS) if _broken else 0.0
	if turned > 0.0:
		var eye := _smooth_point(_eye_reach) + Vector3.UP * _height(_eye_reach)
		var look := _smooth_point(maxf(fields.reach(), _eye_reach + 1.5) + CHASE_AHEAD) + Vector3.UP * 0.2
		shot = _blend(shot, _look_from(eye, look), turned)
		fov = lerpf(fov, CHASE_FOV, turned)
	var into := smoothstep(0.0, 1.0, (_shot_time - _arrive_at + FIELD_LEAD) / FIELD_BLEND) if _arrive_at > 0.0 else 0.0
	if into > 0.0:
		var done := clampf(_in_fields / (fields.fill_seconds() + REST_SECONDS * 0.5), 0.0, 1.0)
		shot = _blend(shot, _look_from(_along(film_way, done), _along(film_look, done)), into)
		fov = lerpf(fov, FIELD_FOV, into)
	cutscene.aim(shot, fov)


func _blend(from: Transform3D, to: Transform3D, amount: float) -> Transform3D:
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), amount)), from.origin.lerp(to.origin, amount))


func _look_from(eye: Vector3, look: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(look - eye), eye)


## Every piece between two points takes the same time, so points far apart make it faster
func _along(way: Path3D, done: float) -> Vector3:
	var at := done * (way.curve.point_count - 1)
	return way.to_global(way.curve.samplef(at))


func _height(reach: float) -> float:
	var before := HEIGHTS[0]
	for step in HEIGHTS:
		if reach < step.x:
			return lerpf(before.y, step.y, smoothstep(before.x, step.x, reach))
		before = step
	return before.y


func _smooth_point(reach: float) -> Vector3:
	var sum := Vector3.ZERO
	for i in 5:
		sum += fields.point_at(reach + (i - 2) * CAMERA_SMOOTH * 0.5)
	return sum / 5.0


func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene


func is_interactable() -> bool:
	var step := Missions.current_step(MISSION)
	return step != null and step.target == spot_id and not _breaking


func start_dialogue(player: Player) -> void:
	if Inventory.count(MALLET) == 0:
		Dialogue.show_dialogue(JAMMED_TEXT, ["Leave"])
		return
	_breaking = true
	player.enter_dialogue()
	MalletSpot.hold(player, MALLET)
	player.equipment.set_drawn(true)
	_player = player
	_walked = 0.0
	_plan_way()
	set_physics_process(true)


func _plan_way() -> void:
	var gate: Node3D = fields.water_gate
	var local := gate.to_local(_player.global_position)
	var here := Vector2(local.x, local.z)
	_way.clear()
	_stuck = 0.0
	_turned = 0.0
	if here.distance_to(STAND) < ARRIVED:
		return
	var points: Array[Vector2] = []
	if absf(here.x) < FRAME.x and absf(here.y) < FRAME.y:
		here = Vector2(here.x, AROUND.y if here.y >= 0.0 else -AROUND.y)
		points.append(here)
	points.append_array(_around(here))
	for point in points:
		_way.append(gate.to_global(Vector3(point.x, 0.0, point.y)))


func _around(from: Vector2) -> Array[Vector2]:
	var direct: Array[Vector2] = [STAND]
	if _is_free(from, STAND):
		return direct
	var best: Array[Vector2] = []
	var shortest := INF
	for side: float in [-1.0, 1.0]:
		var back := Vector2(AROUND.x * side, -AROUND.y)
		var front := Vector2(AROUND.x * side, AROUND.y)
		for tried: Array in [[front, STAND], [back, front, STAND]]:
			var at := from
			var length := 0.0
			var free := true
			for point: Vector2 in tried:
				free = free and _is_free(at, point)
				length += at.distance_to(point)
				at = point
			if free and length < shortest:
				shortest = length
				best.assign(tried)
	return best if not best.is_empty() else direct


func _is_free(from: Vector2, to: Vector2) -> bool:
	for i in 25:
		var at := from.lerp(to, i / 24.0)
		if absf(at.x) < FRAME.x - 0.5 and absf(at.y) < FRAME.y:
			return false
	return true


func _physics_process(delta: float) -> void:
	_walked += delta
	_player.hurtbox.spare(READY_SECONDS + _player.attack_duration + BREATH_SECONDS)
	var gate: Node3D = fields.water_gate
	var facing := (gate.to_global(Vector3(STRIKE_AT.x, 0.0, STRIKE_AT.y)) - gate.to_global(Vector3(STAND.x, 0.0, STAND.y))) * Vector3(1.0, 0.0, 1.0)
	_stuck = _stuck + delta if _player.global_position.distance_to(_last) < STUCK_SPEED * delta else 0.0
	_last = _player.global_position
	if not _way.is_empty() and (_stuck > STUCK_SECONDS or _walked >= WALK_LIMIT):
		_way.clear()
		_put_on_bank()
	if not _way.is_empty():
		var gap := (_way[0] - _player.global_position) * Vector3(1.0, 0.0, 1.0)
		if gap.length() < ARRIVED:
			_way.pop_front()
		else:
			var step := gap.normalized() * _player.walk_speed()
			_player.velocity.x = step.x
			_player.velocity.z = step.z
			if _way.size() > 1 or gap.length() > 0.8:
				facing = gap
		_face(facing, delta)
		return
	_face(facing, delta)
	_turned += delta
	if _turned >= TURN_SECONDS:
		set_physics_process(false)
		var ready := create_tween()
		ready.tween_interval(READY_SECONDS)
		ready.tween_callback(_blow.bind(_player, false))


func _put_on_bank() -> void:
	var spot: Vector3 = fields.water_gate.to_global(Vector3(STAND.x, 0.0, STAND.y))
	var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 3.0, 1, [_player.get_rid()]))
	_player.velocity = Vector3.ZERO
	_player.global_position = ground["position"] if not ground.is_empty() else spot + Vector3.UP


func _face(way: Vector3, delta: float) -> void:
	_player.armature.rotation.y = rotate_toward(_player.armature.rotation.y, _player.yaw_toward(_player.global_position + way), TURN_SPEED * delta)


func _blow(player: Player, last: bool) -> void:
	player.play_attack(last)
	player.start_trail()
	var hit := player.attack_hit_end
	_swing = create_tween()
	_swing.tween_callback(player.slash_effect.play).set_delay(maxf(player.swing_sound_start(), 0.0))
	_swing.parallel().tween_interval(hit)
	_swing.tween_callback(player.slash_effect.end_trails)
	_swing.tween_callback(_strike.bind(player))
	if last:
		_swing.tween_callback(_knock_out)
		_swing.tween_callback(_play.bind(crack_sound))
		_swing.tween_method(_bend, LEAN, BEND, BEND_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_swing.parallel().tween_method(_shudder.bind(_boards()), 0.8, 0.3, BEND_SECONDS)
		_swing.tween_interval(STILL_SECONDS)
		_swing.tween_callback(_break)
		if _cutscene() == null:
			_swing.tween_interval(maxf(player.attack_duration - hit - BEND_SECONDS - STILL_SECONDS, 0.1))
			_swing.tween_callback(_let_go.bind(player))
		return
	_swing.tween_callback(_crack)
	var cutscene := _cutscene()
	if cutscene != null:
		_swing.tween_callback(_go_to_film.bind(cutscene))
		return
	_swing.tween_interval(maxf(player.attack_duration - hit, 0.0) + BREATH_SECONDS)
	_swing.tween_callback(_blow.bind(player, true))


func _go_to_film(cutscene: Cutscene) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fields.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	cutscene.play_act(gate_shot.global_transform, _film, _finish_now)
	cutscene.finished.connect(_film_over, CONNECT_ONE_SHOT)


func _film() -> float:
	_filming = true
	_shot_time = 0.0
	_in_fields = 0.0
	_eye_reach = CHASE_FROM
	_eye_fov = _player.camera.fov
	_player.spring_arm_pivot.rotation.y = _player.yaw_toward(_player.global_position + _downstream() * 5.0 + _downstream().cross(Vector3.UP) * -1.5)
	_player.settle_camera()
	_list_marks()
	_plan_run()
	set_process(true)
	_blow(_player, true)
	var before: float = _player.attack_hit_end + BEND_SECONDS + STILL_SECONDS
	var filled: float = fields.fill_seconds()
	_arrive_at = before + _run_seconds()
	_film_line = create_tween()
	_film_line.tween_interval(before + 0.6)
	_film_line.tween_callback(_player.stop_attack)
	_film_line.tween_interval(_run_seconds() - 2.6)
	_film_line.tween_callback(_wake_animals)
	_film_line.tween_interval(2.0)
	_film_line.tween_callback(_fill)
	_film_line.tween_interval(filled * 0.5)
	_film_line.tween_callback(_startle)
	_film_line.tween_interval(filled * 0.5 + REST_SECONDS)
	_film_line.tween_callback(_go_home)
	return _arrive_at + filled + REST_SECONDS + CROSS_SECONDS


func _wake_animals() -> void:
	_staged = true
	for spot in animals:
		spot.show()
		spot.perform()


func _startle() -> void:
	for spot in animals:
		spot.startle(spot.global_position + Vector3(2.0, 0.0, 2.0))


func _go_home() -> void:
	_filming = false
	set_process(false)
	_cutscene().cross_home(CROSS_SECONDS)


func _finish_now() -> void:
	for line: Tween in [_film_line, _swing, _calm, _flow]:
		if line != null:
			line.kill()
	_filming = false
	_player.slash_effect.end_trails()
	if not _broken:
		_broken = true
		Missions.talked_to(spot_id)
	var things: Array = [_churn, _ride, _rush]
	for more: Array in [_pieces, _bursts, _leaks, _foam, _mists, _sheets]:
		things.append_array(more)
	for thing: Variant in things:
		if is_instance_valid(thing):
			(thing as Node).queue_free()
	_foam.clear()
	_mists.clear()
	_leaks.clear()
	_marks.clear()
	for jolt in _jolts:
		jolt.kill()
	_jolts.clear()
	for bridge in bridges:
		var model := bridge.get_node(^"Model") as Node3D
		model.process_mode = Node.PROCESS_MODE_INHERIT
		model.position.y = 0.0
		model.rotation.x = 0.0
	set_process(false)
	_bend(0.0)
	_boards().transform = Transform3D.IDENTITY
	_jet(0.0)
	fields.churn(0.0)
	fields.release()
	fields.finish_fill()


func _film_over() -> void:
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	if _staged:
		for spot in animals:
			spot.back_to_rest()
	_staged = false
	_let_go(_player)


func _let_go(player: Player) -> void:
	player.stop_attack()
	player.equipment.set_drawn(false)
	player.exit_dialogue()


func _crack() -> void:
	create_tween().tween_method(_shudder.bind(_boards()), 1.0, 0.0, SHUDDER_SECONDS)
	var wedge := _wedge()
	create_tween().tween_property(wedge, ^"position", wedge.position + wedge.basis.y.normalized() * 0.12, 0.08)
	_puff(wedge.global_position, 0.5)
	for spot in LEAKS:
		var leak := _spray(WaterFx.FOUL.lerp(SPRAY, 0.5), 26, 0.55, _downstream() + Vector3.UP * 0.25, 7.0, Vector2(2.6, 3.8), 0.03, 0.8)
		fields.water_gate.add_child(leak)
		leak.position = spot
		leak.emitting = true
		_leaks.append(leak)
	create_tween().tween_method(_bend, 0.0, LEAN, LEAN_SECONDS).set_trans(Tween.TRANS_SINE)
	_play(crack_sound)


func _wedge() -> Node3D:
	return fields.water_gate.get_node(^"Wedge")


func _knock_out() -> void:
	var wedge := _wedge()
	var loose := wedge.duplicate() as Node3D
	loose.process_mode = Node.PROCESS_MODE_ALWAYS
	fields.water_gate.add_child(loose)
	loose.global_transform = wedge.global_transform
	_pieces.append(loose)
	wedge.hide()
	_throw(loose, fields.water_gate.global_basis * Vector3(0.9, 3.4, 2.6), Vector3(6.0, 2.0, -5.0))
	_puff(wedge.global_position, 0.8)


func _boards() -> Node3D:
	return fields.water_gate.get_node(^"Shut")


func _bend(amount: float) -> void:
	for board: GeometryInstance3D in _boards().find_children("*", "GeometryInstance3D", true, false):
		board.set_instance_shader_parameter(&"bend", amount)


func _shudder(left: float, boards: Node3D) -> void:
	boards.position = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * SHUDDER * left
	boards.rotation.z = randf_range(-1.0, 1.0) * SHUDDER * 0.5 * left


func _break() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ahead := _downstream()
	for leak in _leaks:
		leak.queue_free()
	_leaks.clear()
	_boards().transform = Transform3D.IDENTITY
	_bend(0.0)
	_broken = true
	_burst_at = _shot_time
	_fly([], 1.0)
	_burst(_spray(SPRAY, 460, 1.3, ahead + Vector3.UP * 0.7, 36.0, Vector2(2.0, 9.0), 0.6, 0.75), global_position + ahead * 0.2)
	_burst(_mist(1.5, 16), global_position + ahead * 0.7)
	_puff(global_position, 1.3)
	_open_jet()
	_play(break_sound)
	_start_rush()
	fields.release()
	Missions.talked_to(spot_id)
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene == null:
		fields.pour(RUN_SECONDS).finished.connect(_end_rush)
		return
	_flow = create_tween()
	_flow.tween_method(_advance, 0.0, _run_seconds(), _run_seconds())
	cutscene.shake(SHAKE, 0.6)


## Dust and marks of the usual blow would freeze while the scene pauses the game, and play after it
func _strike(player: Player) -> void:
	if _cutscene() == null:
		player.slam_ground()
	else:
		_puff(_wedge().global_position + Vector3.DOWN * 0.3, 0.6)


func _spray(color: Color, amount: int, life: float, way: Vector3, spread: float, speed: Vector2, wide: float, thick: float = 1.0) -> GPUParticles3D:
	var part := WaterFx.spray(color, ceili(amount * DROPS_SHARE), life, way, spread, speed, wide, thick)
	var motion := part.process_material as ParticleProcessMaterial
	motion.scale_min = DROP_SIZES.x * thick
	motion.scale_max = DROP_SIZES.y * thick
	motion.color = Color(color, DROP_SOLID)
	part.draw_pass_1 = DROP
	part.sorting_offset = 1.0
	return part


func _mist(size: float, amount: int) -> GPUParticles3D:
	var part := WaterFx.mist(size * MIST_WIDER, SPRAY, amount)
	(part.process_material as ParticleProcessMaterial).color = MIST_AT_NIGHT if _is_night() else MIST_BY_DAY
	return part


func _is_night() -> bool:
	return fields.day_night.get(&"phase") == fields.NIGHT


func _puff(at: Vector3, size: float) -> void:
	var dust := WaterFx.mist(size, WaterFx.DUST, 7)
	(dust.process_material as ParticleProcessMaterial).color = DUST_AT_NIGHT if _is_night() else DUST_BY_DAY
	_burst(dust, at)


func _burst(part: GPUParticles3D, at: Vector3) -> void:
	part.process_mode = Node.PROCESS_MODE_ALWAYS
	part.one_shot = true
	part.explosiveness = 0.88
	get_parent().add_child(part)
	part.global_position = at
	part.finished.connect(part.queue_free)
	part.restart()
	_bursts = _bursts.filter(is_instance_valid)
	_bursts.append(part)


func _open_jet() -> void:
	var churn := _spray(SPRAY, 180, 0.75, _downstream() * 0.8 + Vector3.UP, 48.0, Vector2(1.0, 4.0), 0.75, 0.6)
	add_child(churn)
	churn.global_position = global_position + _downstream() * 2.3 + Vector3.DOWN * 0.4
	churn.emitting = true
	_churn = churn
	var calm := create_tween().set_parallel()
	_calm = calm
	calm.tween_method(_jet, 0.55, 1.0, 0.18)
	calm.tween_method(_jet, 1.0, 0.0, JET_SECONDS).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	calm.tween_property(churn, ^"amount_ratio", 0.0, JET_SECONDS * 0.7).set_delay(1.0)
	calm.tween_method(fields.churn, 1.0, 0.0, CALM_SECONDS)
	calm.tween_callback(churn.queue_free).set_delay(JET_SECONDS)


func _jet(power: float) -> void:
	_power(power, fields.water_gate.get_node(^"Jet"))


func _power(power: float, jet: Node3D) -> void:
	for sheet: MeshInstance3D in jet.get_children():
		sheet.visible = power > 0.01
		sheet.set_instance_shader_parameter(&"power", power)


func _fly(names: Array, strength: float) -> void:
	var gate: Node3D = fields.water_gate
	var pieces := PIECES.instantiate() as Node3D
	pieces.process_mode = Node.PROCESS_MODE_ALWAYS
	gate.add_child(pieces)
	_pieces = _pieces.filter(is_instance_valid)
	_pieces.append(pieces)
	var last := pieces.create_tween()
	last.tween_interval(FLOAT_SECONDS + 4.0)
	last.tween_callback(pieces.queue_free)
	for piece: Node3D in pieces.get_children():
		if not names.is_empty() and not String(piece.name) in names:
			piece.hide()
			continue
		var at := piece.position
		var high := clampf(at.y, 0.0, 1.4)
		var light := 1.0 if String(piece.name).begins_with("Splinter") else 0.72
		var speed := gate.global_basis * Vector3(at.x * randf_range(1.0, 2.6) + randf_range(-0.6, 0.6), randf_range(1.8, 3.4) + high * 1.2, randf_range(2.6, 5.6)) * light * strength
		if at.x < -0.4:
			speed = gate.global_basis * Vector3(randf_range(0.1, 0.8), randf_range(2.4, 3.8) + high, randf_range(3.6, 6.0)) * light
		if String(piece.name) in LENS_PIECES and _filming:
			speed = _toward_lens(piece.global_position, LENS_PIECES.find(String(piece.name)))
		_throw(piece, speed, Vector3(randf_range(-7.0, 7.0), randf_range(-4.0, 4.0), randf_range(-5.0, 5.0)) * light)


func _toward_lens(from: Vector3, index: int) -> Vector3:
	var lens := gate_shot.global_transform
	var past: Vector3 = lens.origin + lens.basis.z * 0.3 + lens.basis.x * LENS_MISS * [-1.6, 1.0, -0.6][index] + lens.basis.y * LENS_MISS * [0.6, 0.9, -0.8][index]
	var seconds: float = LENS_SECONDS * [1.0, 1.25, 0.8][index]
	return (past - from) / seconds + Vector3.UP * WaterFx.GRAVITY * seconds * 0.5


func _throw(piece: Node3D, speed: Vector3, spin: Vector3) -> void:
	var from := piece.global_position
	var fresh := get_tree().get_first_node_in_group(&"fresh_water")
	var air := 0.5
	var level := from.y - 0.6
	for i in 3:
		air = (speed.y + sqrt(maxf(speed.y * speed.y + 2.0 * WaterFx.GRAVITY * (from.y - level), 0.04))) / WaterFx.GRAVITY
		var spot := from + speed * air
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(spot.x, from.y + 1.2, spot.z), Vector3(spot.x, from.y - 4.0, spot.z), 1))
		level = (hit["position"] as Vector3).y + 0.05 if not hit.is_empty() else level
		if fresh != null:
			level = maxf(level, fresh.level_at(spot))
	var wet: bool = fresh != null and level <= fresh.level_at(from + speed * air) + 0.001
	var turn := piece.global_basis.orthonormalized()
	var fall := piece.create_tween()
	fall.tween_method(_soar.bind(piece, from, speed, turn, spin), 0.0, air, air)
	if wet:
		fall.tween_callback(_dip.bind(piece))
		fall.tween_method(_drift.bind(piece, from + speed * air, turn * Basis.from_euler(spin * air)), 0.0, FLOAT_SECONDS, FLOAT_SECONDS)
	else:
		fall.tween_interval(FLOAT_SECONDS)
	fall.tween_property(piece, ^"global_position:y", -0.6, 1.0).as_relative()


func _soar(t: float, piece: Node3D, from: Vector3, speed: Vector3, turn: Basis, spin: Vector3) -> void:
	piece.global_position = from + speed * t + Vector3.DOWN * WaterFx.GRAVITY * t * t / 2.0
	piece.global_basis = turn * Basis.from_euler(spin * t)


func _dip(piece: Node3D) -> void:
	_burst(_spray(SPRAY, 14, 0.7, Vector3.UP, 40.0, Vector2(1.2, 3.0), 0.15), piece.global_position)


func _drift(t: float, piece: Node3D, from: Vector3, turn: Basis) -> void:
	var flat := Basis(Vector3.UP, turn.get_euler().y + t * 0.4) * Basis(Vector3.RIGHT, PI * 0.5 + 0.12 * sin(t * 3.0 + from.x * 5.0))
	piece.global_basis = Basis(turn.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), smoothstep(0.0, 0.7, t)))
	var fresh := get_tree().get_first_node_in_group(&"fresh_water")
	var spot := piece.global_position + _downstream() * FLOAT_SPEED * smoothstep(0.0, 1.0, t) * get_process_delta_time()
	var level: float = fresh.level_at(spot)
	if level == -INF:
		return
	piece.global_position = Vector3(spot.x, level + 0.03 * sin(t * 5.0 + from.z * 3.0) - 0.12 * exp(-t * 4.0), spot.z)


func _fill() -> void:
	fields.fill()
	_end_rush()
	_play(fill_sound)


func _downstream() -> Vector3:
	return fields.water_gate.global_basis.z.normalized()


func _start_rush() -> void:
	_foam.clear()
	for i in FOAM_ACROSS.size():
		var part := _spray(SPRAY, 220, 0.6, Vector3.UP, 52.0, Vector2(1.0, 3.8), 0.34, 0.75)
		(part.process_material as ParticleProcessMaterial).inherit_velocity_ratio = 0.55
		_foam.append(part)
	_mists.clear()
	for i in LIP_ACROSS.size():
		var cloud := _mist(0.75, 18)
		(cloud.process_material as ParticleProcessMaterial).color.a = MIST_SOLID
		(cloud.process_material as ParticleProcessMaterial).inherit_velocity_ratio = 0.72
		cloud.lifetime = 0.6
		_mists.append(cloud)
	_ride = FloodRide.new()
	_ride.fields = fields
	add_child(_ride)
	for part: GPUParticles3D in _foam + _mists:
		add_child(part)
		part.emitting = true
	set_process(true)
	if rush_sound == null:
		return
	_rush = _loop_rush()


func _loop_rush() -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = rush_sound
	speaker.bus = &"SFX"
	add_child(speaker)
	speaker.play()
	speaker.finished.connect(speaker.queue_free)
	var again := speaker.create_tween()
	again.tween_interval(RUSH_AGAIN)
	again.tween_callback(_rush_again)
	again.tween_property(speaker, ^"volume_linear", 0.0, 1.8)
	return speaker


func _rush_again() -> void:
	_rush = _loop_rush()
	_rush.volume_linear = 0.0
	_rush.create_tween().tween_property(_rush, ^"volume_linear", 1.0, 0.8)


func _end_rush() -> void:
	set_process(_filming)
	for part: GPUParticles3D in _foam + _mists:
		part.emitting = false
		var rest := part.create_tween()
		rest.tween_interval(1.0)
		rest.tween_callback(part.queue_free)
	_foam.clear()
	_mists.clear()
	_ride.settle()
	if is_instance_valid(_rush):
		var fade := _rush.create_tween()
		fade.tween_property(_rush, ^"volume_linear", 0.0, 1.5)
		fade.tween_callback(_rush.queue_free)


func _play(sound: AudioStream) -> void:
	if sound == null:
		return
	var speaker := AudioStreamPlayer.new()
	speaker.stream = sound
	speaker.bus = &"SFX"
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()
