## The farmer opens a row of earth, one step back after each two blows, then walks round and begins again
extends "res://characters/npcs/npc_routine.gd"

const STRIDE := 0.27
const PLACES := 13
const LOOP_FROM := 1.5
const LOOP_TO := 4.4
const WIPES_EVERY := 4
const SHOULDER := Vector3(-0.2, 0.5, 0.13)
const SHOULDER_WAY := Vector3(-0.1, 0.62, -0.75)
const BESIDE := 0.5

var _home: Transform3D
var _row := 0
var _job := &"dig"
var _wipes := false
var _held_still := false


func _ready() -> void:
	super()
	_home = _npc.global_transform


func _works_on_the_way() -> bool:
	return _job == &"back"


func _clip() -> StringName:
	return rest if _job == &"round" else work


func _rate() -> float:
	return 0.0 if _held_still and _clip() == work else 1.0


func _next() -> void:
	match _job:
		&"dig", &"back":
			_job = &"dig"
			_held_still = false
			_wipes = _row % WIPES_EVERY == WIPES_EVERY - 1
			play({"time": INF, "look": [0.0, Vector3(0.05, 0.0, 0.6)]})
		&"round":
			_job = &"dig"
			play({"time": INF, "look": [0.0, Vector3(0.05, 0.0, 0.6)]})


func _resume() -> void:
	if is_walking():
		return
	_act = {}
	_held_still = false


func _live(delta: float) -> void:
	if not body.live:
		return
	var hand: Dictionary = body.hands.get_or_add("r", {"at": SHOULDER, "way": SHOULDER_WAY, "roll": 0.0, "on": 0.0})
	hand["on"] = move_toward(hand["on"], 1.0 if _job == &"round" else 0.0, delta * 1.6)
	if is_walking():
		body.look = Vector3(0.0, 0.5, 1.2) if _job == &"round" else Vector3(0.05, 0.0, 0.6)
		return
	if _job != &"dig" or animations.current_animation != work or _act.is_empty():
		return
	var at := animations.current_animation_position
	if _wipes:
		body.look = Vector3(0.05, 0.0, 0.6) if at < LOOP_TO else Vector3.INF
		if at < LOOP_FROM and _act_time > LOOP_TO:
			_wipes = false
			_step_back()
	elif at >= LOOP_TO:
		if at > LOOP_TO + 0.4:
			return
		animations.seek(LOOP_FROM + at - LOOP_TO, true)
		_step_back()


func _step_back() -> void:
	_row += 1
	_held_still = true
	if _row >= PLACES:
		_row = 0
		_job = &"round"
		_held_still = false
		go([_along(BESIDE, -STRIDE * (PLACES - 1.5)), _along(BESIDE, -0.35), _along(0.0, 0.0)], _home.basis.get_euler().y)
		return
	_job = &"back"
	go([_along(0.0, -STRIDE * _row)], _home.basis.get_euler().y, true)


func _along(aside: float, ahead: float) -> Vector3:
	return _home * Vector3(aside, 0.0, ahead)
