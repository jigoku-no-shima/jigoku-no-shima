## Hisako sweeps the leaves along her porch and off its edge, looks at the clean boards and starts over
extends "res://characters/npcs/npc_routine.gd"

const Leaves := preload("res://characters/npcs/porch_leaves.gd")
const SWING := 1.25
const STAND := 3.7
const DONE_AT := 6.2
const SLOW := 0.17
const BRISK := 0.5
const STEPS := Vector3(0.74, 0.0, 0.74)
const STEPS_YAW := deg_to_rad(22.0)
const CARRY := Vector3(-0.15, 0.65, 0.14)
const CARRY_WAY := Vector3(0.05, -0.85, 0.5)
const BEFORE := Vector3(0.0, 0.0, 0.62)

@export var leaves: Leaves

var _home: Transform3D
var _job := &"begin"


func _ready() -> void:
	super()
	_home = _npc.global_transform
	leaves.lay(_home)
	struck.connect(_on_swing)


func _works_on_the_way() -> bool:
	return _job == &"along"


func _clip() -> StringName:
	return rest if _job in [&"back", &"wait"] else work


func _rate() -> float:
	return 0.0 if _job == &"look" and animations.current_animation_position >= DONE_AT else 1.0


func _next() -> void:
	match _job:
		&"begin":
			_job = &"along"
			pace = SLOW
			go([_home * STEPS], _yaw(STEPS_YAW))
		&"along":
			_job = &"fling"
			_rewind()
			play({"time": SWING * 2.0 + 0.3, "calls": [[SWING + 0.12, _fling], [SWING * 2.0 + 0.1, _fling]], "look": [0.0, BEFORE, 0.3, BEFORE], "lean": [0.0, 0.0, 0.5, 4.0]})
		&"fling":
			_job = &"look"
			var far := Vector3(0.0, 0.0, 1.3)
			play({"time": DONE_AT - SWING * 2.0 - 0.3, "look": [0.0, BEFORE, 1.2, far, 1.9, Vector3(-0.7, 0.0, 0.7), 2.7, Vector3(0.5, 0.1, 0.9), 3.4, far], "lean": [0.0, 4.0, 0.8, 0.0]})
		&"look":
			_job = &"back"
			pace = BRISK
			go([_home * Vector3.ZERO], _yaw(0.0))
		&"back":
			_job = &"wait"
			leaves.drop_one(_home * Vector3(0.0, 0.0, 0.55))
			play({"time": 3.4, "lean": [0.0, 0.0, 2.2, 0.0, 2.8, 6.0]})
		&"wait":
			_job = &"start"
			play({"time": SWING * 2.0, "look": [0.0, BEFORE, 0.4, BEFORE], "lean": [0.0, 0.0, 0.5, 0.0]})
		&"start":
			_job = &"begin"
			_next()


func _resume() -> void:
	if is_walking():
		return
	_act = {}
	match _job:
		&"fling":
			_job = &"along"
		&"start":
			_job = &"wait"


func _rewind() -> void:
	if animations.current_animation == work:
		animations.seek(fposmod(animations.current_animation_position, SWING))


func _live(delta: float) -> void:
	if not body.live:
		return
	if animations.current_animation == work and _job not in [&"fling", &"look"] and animations.current_animation_position >= SWING * 2.0:
		animations.seek(animations.current_animation_position - SWING * 2.0)
	var hand: Dictionary = body.hands.get_or_add("r", {"at": CARRY, "way": CARRY_WAY, "roll": 0.0, "on": 0.0})
	hand["on"] = move_toward(hand["on"], 1.0 if _job == &"back" else 0.0, delta * 1.8)
	if is_walking():
		body.look = Vector3(0.0, 0.6, 1.2) if _job == &"back" else BEFORE
	elif _job == &"wait":
		body.look = _npc.global_transform.affine_inverse() * leaves.falling_at(_npc.global_transform * BEFORE)


func _on_swing() -> void:
	leaves.stir(_home.basis * Vector3(0.7, 0.0, 0.7))


func _fling() -> void:
	leaves.fling(_npc.global_transform * BEFORE, _home.basis * Vector3(-0.1, 0.0, 1.0))


func _yaw(turn: float) -> float:
	return _home.basis.get_euler().y + turn
