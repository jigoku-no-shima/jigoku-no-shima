## A villager who works in several places: walks between them, plays timed moves and goes on after a talk
extends "res://characters/npcs/npc_work.gd"

const Body := preload("res://characters/npcs/work_body.gd")
const Wading := preload("res://characters/npcs/wading.gd")
const WorkState := preload("res://characters/npcs/states/npc_work_state.gd")
const STATE := &"Work"
const AWAKE := 45.0
const PUSH := 1.6
const TURN := deg_to_rad(210.0)
const TURN_PUSH := deg_to_rad(900.0)
const CORNER := 0.16
const THERE := 0.012
const ROOM := 0.5
const CLIMB := 1.1
const CHANNELS: Array[StringName] = [&"lean", &"twist", &"side", &"drop", &"ahead", &"look"]

@export var step_sound: AudioStream

var body: Body
var pace := 0.62

var _route: Array[Vector3] = []
var _route_yaw := 0.0
var _act: Dictionary = {}
var _act_time := 0.0
var _told := 0
var _cut_off := false
var _pace := 0.0
var _turning := 0.0
var _backwards := false


func _ready() -> void:
	super()
	var state := WorkState.new()
	state.name = STATE
	state.work = self
	_npc.get_node(^"StateMachine").add_child(state)
	body = _new_body()
	body.name = "WorkBody"
	body.npc = _npc
	(_npc.find_child("Skeleton3D", true, false) if not _npc.has_node(^"Model") else _npc.get_node(^"Model").find_child("Skeleton3D", true, false)).add_child(body)
	body.stepped.connect(_on_step)


func _new_body() -> Body:
	return Body.new()


func is_walking() -> bool:
	return not _route.is_empty()


func is_working() -> bool:
	if is_walking():
		return _works_on_the_way() and _is_free() and _npc.state_machine.current_state.name == STATE
	return _is_free() and _npc.state_machine.current_state.name == &"Idle" and _faces_home()


func _works_on_the_way() -> bool:
	return false


func _faces_home() -> bool:
	return absf(angle_difference(_npc.rotation.y, _npc.home_yaw)) < FACING


func _is_free() -> bool:
	return not _npc.is_talking() and not (get_tree().paused and not _npc.can_process()) and _npc.state_machine.current_state != null


func _process(delta: float) -> void:
	if not _npc.is_talking() and not animations.can_process():
		return
	var awake := _npc.distance_to_player() < AWAKE
	var working := is_working()
	body.live = (working and awake) or (is_walking() and _npc.state_machine.current_state != null and _npc.state_machine.current_state.name == STATE)
	if not body.live:
		_cut_off = _cut_off or not (get_tree().paused and not _npc.can_process())
	elif working and _cut_off:
		_cut_off = false
		_resume()
	if working and not is_walking():
		_advance(delta, awake)
	if is_walking() and _is_free() and _npc.state_machine.current_state.name == &"Idle" and _npc.turn_speed() == 0.0 and _faces_home():
		_npc.state_machine.change_state(STATE)
	var clip := _clip() if body.live or working else rest
	if animations.current_animation != clip:
		animations.play(clip, BLEND)
		if clip == work:
			animations.seek(0.0)
	var before := animations.current_animation_position
	animations.advance(delta * (_rate() if body.live else 1.0))
	if clip == work and body.live and _rate() > 0.0:
		_play_beats(before, animations.current_animation_position)
	_live(delta)


func _advance(delta: float, awake: bool) -> void:
	if _act.is_empty():
		_next()
		return
	if not awake:
		return
	_act_time += delta
	var calls: Array = _act.get("calls", [])
	while _told < calls.size() and _act_time >= (calls[_told][0] as float):
		_told += 1
		(calls[_told - 1][1] as Callable).call()
	_pose(_act, _act_time)
	if _act_time >= (_act["time"] as float):
		_act = {}


func _pose(act: Dictionary, time: float) -> void:
	for channel in CHANNELS:
		if act.has(channel):
			body.set(channel, key(act[channel], time))
	for arm: String in ["l", "r"]:
		if act.has(arm):
			for channel: String in act[arm]:
				body.hands.get_or_add(arm, {})[channel] = key(act[arm][channel], time)


static func key(keys: Array, time: float) -> Variant:
	for i in range(2, keys.size(), 2):
		if time < keys[i]:
			return lerp(keys[i - 1], keys[i + 1], smoothstep(keys[i - 2], keys[i], time))
	return keys[-1]


## Plays a move from the pose he is in
func play(act: Dictionary) -> void:
	for channel: StringName in CHANNELS:
		if act.has(channel) and act[channel].size() > 2:
			act[channel][1] = body.get(channel) if channel != &"look" or body.look != Vector3.INF else act[channel][1]
	for arm: String in ["l", "r"]:
		for channel: String in act.get(arm, {}):
			var keys: Array = act[arm][channel]
			if keys.size() > 2 and body.hands.has(arm) and body.hands[arm].has(channel):
				keys[1] = body.hands[arm][channel]
				if channel == "roll":
					keys[1] -= 360.0 * roundf((keys[1] - keys[3]) / 360.0)
	_act = act
	_act_time = 0.0
	_told = 0


func go(points: Array[Vector3], yaw: float, backwards := false) -> void:
	_act = {}
	_backwards = backwards
	_route = points
	_route_yaw = yaw


func stop_walking() -> void:
	_npc.velocity = Vector3.ZERO
	_npc.home_position = _npc.global_position
	_npc.home_yaw = _npc.rotation.y
	_pace = 0.0
	_turning = 0.0
	body.speed = 0.0
	body.turning = 0.0


func walk(delta: float) -> void:
	if _route.is_empty():
		_npc.state_machine.change_state(&"Idle")
		return
	var at := _npc.global_position
	while _route.size() > 1 and _flat(_route[0] - at).length() < CORNER:
		_route.pop_front()
	var way := _flat(_route[0] - at)
	var left := way.length()
	var last := _route.size() == 1
	for i in range(1, _route.size()):
		left += _flat(_route[i] - _route[i - 1]).length()
	var arrived := last and way.length() < THERE
	var goal_yaw := _route_yaw if arrived or (last and way.length() < 0.08) else atan2(way.x, way.z) + (PI if _backwards else 0.0)
	var gap := angle_difference(_npc.rotation.y, goal_yaw)
	_turning = move_toward(_turning, signf(gap) * minf(TURN, sqrt(2.0 * TURN_PUSH * 0.5 * absf(gap))), TURN_PUSH * delta)
	_npc.rotation.y += clampf(_turning * delta, -absf(gap), absf(gap))
	var wanted := 0.0
	if not arrived and not _is_in_the_way(way):
		wanted = minf(pace * (0.6 if _backwards else 1.0), sqrt(2.0 * PUSH * 0.6 * left) + 0.02) * (1.0 if last and way.length() < 0.08 else clampf(1.35 - absf(gap) * 1.3, 0.0, 1.0))
	_pace = move_toward(_pace, wanted, PUSH * delta)
	var step := way.limit_length(_pace * delta) if not arrived else Vector3.ZERO
	at += step
	at.y = move_toward(at.y, body.ground(at, at.y), CLIMB * absf(at.y - body.ground(at, at.y)) * 6.0 * delta + 0.02 * delta)
	_npc.global_position = at
	_npc.velocity = step / delta
	body.speed = step.length() / delta
	body.heading = way.normalized()
	body.backwards = _backwards
	body.turning = _turning if absf(gap) > 0.02 else 0.0
	body.left_to_go = left
	if arrived and absf(gap) < 0.02 and body.is_settled():
		_npc.rotation.y = _route_yaw
		_route = []
		_npc.state_machine.change_state(&"Idle")


func _is_in_the_way(way: Vector3) -> bool:
	var player := _npc.get_player()
	if player == null:
		return false
	var to := player.global_position - _npc.global_position
	return absf(to.y) < 0.8 and _flat(to).length() < ROOM and _flat(to).dot(way) > 0.0


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


func _on_step(at: Vector3) -> void:
	if (_npc.get_node(^"Wading") as Wading).foot_down(at):
		return
	if step_sound != null:
		Spot.play_at(_npc, step_sound, at, 9.0, -17.0)


## Clip under the moves
func _clip() -> StringName:
	return rest


## Speed of the clip
func _rate() -> float:
	return 1.0


## Chooses what comes after a finished walk or move
func _next() -> void:
	pass


## Goes on after a talk or another break
func _resume() -> void:
	_act = {}


func _live(_delta: float) -> void:
	pass
