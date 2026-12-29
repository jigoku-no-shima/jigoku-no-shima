## Tetsu's round: heats a blade in the fire, hammers it, quenches it, hangs it up, lays the older one of the next kind in the crate and takes raw iron out
extends "res://characters/npcs/npc_routine.gd"

const SmithBody := preload("res://characters/npcs/smith_body.gd")
const HOT := preload("res://assets/village/hot_metal.gdshader")
const HAMMER := preload("res://assets/village/smith_hammer.glb")
const RUSTLE := preload("res://assets/sfx/life/cloth.tres")
const NEAR := 3.0
const COOLS := 0.034
const GLOWS := 0.2
const WORKABLE := 0.42
const STEAMS := 0.1
const CARRY: Array[Vector3] = [Vector3(0.2, 0.55, 0.13), Vector3(0.24, 0.95, 0.12), Vector3(1.0, 0.0, 0.0)]
const DOWN: Array[Vector3] = [Vector3(0.2, 0.43, 0.05), Vector3(0.0, -0.25, 0.97), Vector3(1.0, 0.0, 0.0)]
const HAMMER_HELD: Array[Vector3] = [Vector3(-0.2, 0.53, 0.12), Vector3(-0.2, 0.93, 0.25), Vector3(-1.0, 0.0, 0.0)]
const RIGHT_FREE: Array[Vector3] = [Vector3(-0.235, 0.43, 0.05), Vector3(0.0, -0.25, 0.97), Vector3(-1.0, 0.0, 0.0)]
const HAMMER_LAID: Array[Vector3] = [Vector3(-0.05, 0.514, 0.243), Vector3(0.3, 0.0, 0.954), Vector3(0.0, 1.0, 0.0)]
const HAMMER_UP: Array[Vector3] = [Vector3(-0.26, 0.67, 0.14), Vector3(-0.14, 0.86, -0.42), Vector3(-1.0, 0.0, 0.0)]
const HAMMER_WAY := Vector3(0.36, -0.06, 0.93)
const ELBOW_OUT := Vector3(-0.2, 0.9, 0.2)
const HEAD_AT := 0.165
const FACE_AT := 0.0605
const FALL := 0.2
const ANVIL_TOP := 0.791
const ON_ANVIL := Vector3(0.2, 0.0, 0.16)
const ALONG_ANVIL := Vector3(-0.64, 0.0, 0.77)
## Standing on its back the blade needs his knuckles down, flat they point ahead
const EDGE_BACK := Vector3(0.77, 0.0, 0.64)
const STRAW := 0.305
const PULLS_OUT := 0.45
## A blade on its way between the rack and upright, clear of his face
const SWINGS: Array[Vector3] = [Vector3(0.17, 0.6, 0.19), Vector3(-0.7, 0.7, 0.05), Vector3(0.5, 0.6, 0.0)]
const SWINGS_BY := 0.95
## Left shoulder ahead, so that his head stays away from the rack
const REACHES := -32.0
## "hold" and "hang" are the grip in his fist and on the rack, "edge" is -1 for a blade held edge to the palm, "low" and "high" its width on the anvil, "fire" where he stands at it
const PIECES: Array[Dictionary] = [
	{"scene": "res://systems/items/models/sword.tscn", "hold": -0.012, "hang": -0.065, "edge": 1.0, "low": 0.037, "high": 0.029, "blow": 0.3, "from": 0.045, "to": 0.52, "fire": -0.17, "dip": Vector3(0.0, -0.6, 0.8), "talk": Vector3(0.5, 0.84, -0.2)},
	{"scene": "res://systems/items/models/katana.tscn", "hold": -0.078, "hang": -0.13, "edge": 1.0, "low": 0.022, "high": 0.018, "blow": 0.33, "from": 0.04, "to": 0.68, "fire": 0.04, "dip": Vector3(0.0, -0.58, 0.815), "talk": Vector3(0.45, 0.88, -0.15)},
	{"scene": "res://systems/items/models/tanto.tscn", "hold": -0.015, "hang": -0.045, "edge": 1.0, "low": 0.027, "high": 0.02, "blow": 0.25, "from": 0.015, "to": 0.28, "fire": -0.42, "dip": Vector3(0.0, -0.66, 0.75), "talk": Vector3(0.72, 0.62, -0.25)},
]
## In the smithy: where he stands, and the way he faces
const ANVIL := Vector3(-0.1, 0.3, 0.3)
const FIRE := Vector3(1.18, 0.1, -0.36)
const TROUGH := Vector3(0.9, 0.1, 1.3)
const RACK := Vector3(1.8, 0.1, 0.45)
const CRATE := Vector3(-0.32, 0.1, -0.42)
## Keeps the light of the fire out of his head
const LIGHT_ASIDE := Vector3(-0.15, 1.0, 0.15)
const CORNER_IN := Vector3(0.62, 0.1, 0.4)
const CORNER_OUT := Vector3(0.95, 0.1, 0.85)
const BY_THE_ANVIL := Vector3(0.45, 0.1, -0.02)

@export var plunge_sound: AudioStream
@export var fire_sound: AudioStream
@export var hang_sound: AudioStream

var heat := 0.75

var _forge: Node3D
var _held: MeshInstance3D
var _pieces: Array[MeshInstance3D] = []
var _looks: Array[ShaderMaterial] = []
var _scale: Array[float] = [1.0, 0.0, 0.0]
var _at := 0
var _job := &"hammer"
var _blows := 0
var _in_fire := false
var _shedding := false
var _raw := true
var _hits: Array[float] = []
var _hit_at := Vector3.ZERO
var _clear := 0.0
var _in_hand := true
var _hammer_mesh: MeshInstance3D
var _laid: MeshInstance3D
var _sparks: GPUParticles3D
var _glow: OmniLight3D
var _light: OmniLight3D
var _light_at: Vector3


func _ready() -> void:
	super()
	_held = _npc.find_child("tongs", true, false) as MeshInstance3D
	_find_forge.call_deferred()


func _new_body() -> Body:
	return SmithBody.new()


func _find_forge() -> void:
	for forge: Node3D in get_tree().get_nodes_in_group(&"smithy"):
		if forge.global_position.distance_to(_npc.global_position) < NEAR:
			_forge = forge
	if _forge == null:
		return
	var hammer := _npc.find_child("hammer", true, false) as MeshInstance3D
	var forged := HAMMER.instantiate()
	var iron := forged.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	hammer.mesh = iron.mesh
	hammer.transform = Transform3D.IDENTITY
	for i in iron.mesh.get_surface_count():
		hammer.set_surface_override_material(i, iron.get_active_material(i))
	forged.free()
	_hammer_mesh = hammer
	_laid = hammer.duplicate() as MeshInstance3D
	_forge.add_child(_laid)
	var way := HAMMER_LAID[1].normalized()
	_laid.transform = Transform3D(Basis.IDENTITY, ANVIL) * Transform3D(Basis(way.cross(Vector3.UP), way, Vector3.UP), HAMMER_LAID[0])
	_laid.hide()
	var rack := _forge.get_node(^"WeaponRack")
	for i in PIECES.size():
		var model := (load(PIECES[i]["scene"]) as PackedScene).instantiate()
		var piece := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		piece.owner = null
		piece.get_parent().remove_child(piece)
		model.free()
		var look := ShaderMaterial.new()
		look.shader = HOT
		look.set_shader_parameter(&"from", PIECES[i]["from"])
		look.set_shader_parameter(&"to", PIECES[i]["to"])
		piece.material_overlay = look
		piece.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -(PIECES[i]["hang"] as float), 0.0))
		rack.get_node("Slot%d" % (i + 1)).add_child(piece)
		_pieces.append(piece)
		_looks.append(look)
	_sparks = (_forge.get_node(^"Sparks") as GPUParticles3D).duplicate()
	var flight := _sparks.process_material.duplicate() as ParticleProcessMaterial
	flight.direction = Vector3.UP
	flight.spread = 75.0
	flight.initial_velocity_min = 0.9
	flight.initial_velocity_max = 2.4
	flight.gravity = Vector3(0.0, -5.0, 0.0)
	flight.scale_min = 0.2
	flight.scale_max = 0.5
	_sparks.process_material = flight
	_sparks.lifetime = 0.5
	_sparks.amount = 22
	_light = _forge.get_node(^"Light")
	_light_at = _light.position
	_forge.add_child(_sparks)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.45, 0.15)
	_glow.omni_range = 0.9
	_glow.omni_attenuation = 1.4
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 15.0
	_glow.distance_fade_length = 6.0
	_held.add_child(_glow)
	_take_in_hand(true)
	body.keeps = "lr"
	body.settle()
	body.hands = {"l": _hand(CARRY), "r": _hand(HAMMER_HELD)}
	struck.connect(_on_blow)


func _place_of(spot: Vector3) -> Vector3:
	return _forge.global_transform * spot


func _yaw_of(angle: float) -> float:
	var way := _forge.global_basis * Vector3(sin(angle), 0.0, cos(angle))
	return atan2(way.x, way.z)


func _clip() -> StringName:
	return work if _forge == null and _job == &"hammer" and not is_walking() else rest


func _next() -> void:
	if _forge == null:
		play({"time": 5.0})
		return
	if Missions.waits_for(_npc.npc_id) != &"" and _job != &"hammer" and _held.visible:
		if _job != &"to_anvil":
			_leave(&"to_anvil", [CORNER_IN, ANVIL], 0.0)
			return
		heat = 1.0
	match _job:
		&"hammer":
			_blows += 1
			if Missions.waits_for(_npc.npc_id) != &"":
				heat = 1.0
				_blows = (_blows - 1) % 2 + 1
				_hammer()
			elif _blows <= 3:
				_hammer()
			else:
				_leave(&"to_trough", [CORNER_IN, TROUGH], PI / 2.0)
		&"cold":
			_job = &"cooling"
			play(_put_hammer_away() if _in_hand else {"time": 0.1})
		&"cooling":
			_leave(&"to_fire", [BY_THE_ANVIL, _fire()], PI)
		&"to_trough":
			_job = &"quench"
			play(_quench())
		&"quench":
			_leave(&"to_rack", [CORNER_OUT, RACK], PI / 2.0)
		&"to_rack":
			_job = &"hang"
			play(_hang())
		&"hang":
			_at = (_at + 1) % PIECES.size()
			_job = &"take"
			play(_take())
		&"take":
			_raw = false
			_leave(&"to_crate", [Vector3(0.6, 0.1, -0.3), CRATE], PI)
		&"to_crate":
			_job = &"store"
			play(_store())
		&"store":
			_leave(&"to_fire", [_fire()], PI)
		&"to_fire":
			_job = &"heat"
			play(_heat())
		&"heat":
			_leave(&"to_anvil", [BY_THE_ANVIL, ANVIL], 0.0)
		&"empty":
			_leave(&"hang", [CORNER_IN, TROUGH, CORNER_OUT, RACK], PI / 2.0)
		&"to_anvil":
			if heat < WORKABLE:
				_leave(&"to_fire", [BY_THE_ANVIL, _fire()], PI)
				return
			_job = &"hammer"
			_blows = 1
			_hammer()


func _resume() -> void:
	_act = {}
	_in_fire = false
	if _forge == null or is_walking():
		return
	match _job:
		&"hammer":
			if heat < WORKABLE and Missions.waits_for(_npc.npc_id) == &"":
				_job = &"cold"
			else:
				_blows = maxi(_blows - 1, 0)
		&"cooling":
			_job = &"cold"
		&"heat":
			_job = &"to_fire"
		&"quench":
			if _scale[_at] >= 1.0:
				_job = &"to_trough"
		&"hang":
			if _held.visible:
				_job = &"to_rack"
		&"take":
			if not _held.visible:
				_job = &"hang"
				_at = (_at + PIECES.size() - 1) % PIECES.size()
		&"store":
			if not _raw:
				_job = &"to_crate"


## At the anvil with both hands empty. His next way is to the rack for a new blade
func start_over() -> void:
	_route = []
	_act = {}
	_npc.home_position = _spot
	if _forge == null:
		return
	_in_fire = false
	_shedding = false
	_held.hide()
	_pieces[_at].show()
	_in_hand = false
	_hammer_mesh.hide()
	_laid.show()
	heat = 0.0
	_job = &"empty"


## The top of the anvil from where he stands
func _top() -> float:
	return _place_of(Vector3(0.0, ANVIL_TOP, 0.0)).y - _npc.global_position.y


func _fire() -> Vector3:
	return Vector3(FIRE.x, FIRE.y, PIECES[_at]["fire"])


func _leave(job: StringName, spots: Array, facing: float) -> void:
	_job = job
	var points: Array[Vector3] = []
	for spot: Vector3 in spots:
		points.append(_place_of(spot))
	go(points, _yaw_of(facing))


func _hand(pose: Array[Vector3], shut := 1.0) -> Dictionary:
	return {"at": pose[0], "way": pose[1], "back": pose[2], "elbow": Vector3.ZERO, "close": shut, "on": 1.0}


## One hand's keys from rows of time, at, way and back
func _keys(rows: Array, close: Array = [0.0, 1.0], elbow := Vector3.ZERO) -> Dictionary:
	var out := {"at": [], "way": [], "back": [], "on": [0.0, 1.0], "close": close, "elbow": [0.0, Vector3.ZERO, 0.5, elbow]}
	for row: Array in rows:
		out["at"].append_array([row[0], row[1]])
		out["way"].append_array([row[0], row[2]])
		out["back"].append_array([row[0], row[3]])
	return out


func _row(time: float, pose: Array[Vector3]) -> Array:
	return [time, pose[0], pose[1], pose[2]]


## Three blows on the flat, two on the back, two on the flat again. His hand turns the blade in between
func _hammer() -> void:
	var piece := PIECES[_at]
	var on_edge := _blows == 2
	var fetch := 0.0 if _in_hand else 0.9
	var from: float = (0.8 if _blows == 1 else 1.35) + fetch
	var count := 3 if _blows == 1 else 2
	_hits.clear()
	for i in count:
		_hits.append(from + 0.35 + 1.0 * i)
	var last := _hits[-1] + 0.45
	var back := EDGE_BACK if on_edge else Vector3.UP
	var lies := ON_ANVIL + Vector3.UP * (_top() + ((piece["low"] as float) if on_edge else 0.009))
	var over := lies + Vector3(0.0, 0.07, 0.0)
	var raised := ALONG_ANVIL + Vector3.UP * 0.22
	_hit_at = lies + ALONG_ANVIL * (piece["blow"] as float) + Vector3.UP * ((piece["high"] as float) if on_edge else 0.009)
	var rows := [_row(0.0, CARRY)]
	if fetch > 0.0:
		rows.append(_row(fetch, CARRY))
	elif _blows > 1:
		rows.append([0.35, over, raised, EDGE_BACK if not on_edge else Vector3.UP])
	rows.append([from - 0.3, over, raised, back])
	rows.append([from, lies, ALONG_ANVIL, back])
	rows.append([last, lies, ALONG_ANVIL, back])
	var act := {"time": last + 0.05, "lean": [0.0, 0.0, from, 8.0, last, 8.0], "look": [0.0, _hit_at, 1.0, _hit_at], "calls": []}
	if fetch > 0.0:
		act["calls"].append([0.55, _pick_up])
	for hit in _hits:
		act["calls"].append([hit, _strike])
	if _blows == 3 and Missions.waits_for(_npc.npc_id) == &"":
		rows.append([last + 0.35, over, raised, back.lerp(CARRY[2], 0.4)])
		rows.append(_row(last + 0.95, CARRY))
		act["time"] = last + 2.05
		act["lean"].append_array([last + 1.5, 8.0, last + 2.0, 0.0])
		act["calls"].append([last + 1.45, _lay_down])
	act["l"] = _keys(rows)
	play(act)


func _strike() -> void:
	struck.emit()
	_clink(work_sound, _npc.global_transform * _hit_at, -3.0)


func _pick_up() -> void:
	_in_hand = true
	_hammer_mesh.show()
	_laid.hide()


func _lay_down() -> void:
	_in_hand = false
	_hammer_mesh.hide()
	_laid.show()
	_clink(work_sound, _laid.global_position, -20.0)


func _put_hammer_away() -> Dictionary:
	_hits.clear()
	return {"time": 1.5, "calls": [[0.7, _lay_down]], "lean": [0.0, 0.0, 0.7, 8.0, 1.4, 0.0], "look": [0.0, HAMMER_LAID[0], 1.5, HAMMER_LAID[0]], "l": _keys([_row(0.0, CARRY), _row(0.5, CARRY)])}


## The hammer falls fast, springs off the iron and is lifted slowly
func _swing() -> void:
	var fallen := 0.0
	for hit in _hits:
		var past := _act_time - hit
		if past > -FALL and past <= 0.0:
			fallen = pow(1.0 + past / FALL, 1.7)
		elif past > 0.0 and past < 0.62:
			fallen = 1.0 - smoothstep(0.0, 0.62, past)
	var way := HAMMER_WAY.normalized()
	var down: Array[Vector3] = [_hit_at + Vector3.UP * FACE_AT - way * HEAD_AT, way, Vector3(-1.0, 0.0, 0.36)]
	var turn := Quaternion(HAMMER_UP[1].normalized(), way)
	var pose: Array[Vector3] = [HAMMER_UP[0].lerp(down[0], fallen) + Vector3(-0.05, 0.05, 0.05) * sin(fallen * PI), Quaternion.IDENTITY.slerp(turn, fallen) * HAMMER_UP[1].normalized(), HAMMER_UP[2].lerp(down[2], fallen)]
	body.lean += 5.0 * fallen
	body.twist = 8.0 * fallen
	_lead("r", 1.0 - exp(-lerpf(9.0, 600.0, smoothstep(0.0, 0.25, fallen)) * get_process_delta_time()), pose)


## His right hand: takes the hammer off the anvil, strikes, lays it down again
func _use_right(delta: float) -> void:
	var share := 1.0 - exp(-9.0 * delta)
	body.hands["r"]["firm"] = _in_hand
	var laid_at: float = _hits[-1] + 1.9 if not _hits.is_empty() else 0.7
	var over: Array[Vector3] = [HAMMER_LAID[0] + Vector3(-0.02, 0.08, -0.02), HAMMER_LAID[1], HAMMER_LAID[2]]
	if not _in_hand:
		if _hits.is_empty() or _act_time > laid_at - 0.05:
			_lead("r", share, HAMMER_HELD, 0.0, 0.0)
		else:
			_lead("r", 1.0 - exp(-13.0 * delta), HAMMER_LAID, 0.0 if _act_time < 0.4 else 1.0, 1.0)
	elif _hits.is_empty() or (_blows == 3 and _act_time > _hits[-1] + 0.75):
		_lead("r", 1.0 - exp(-13.0 * delta), over if _act_time < laid_at - 0.4 else HAMMER_LAID)
	elif _act_time > _hits[0] - 1.0:
		_swing()
	else:
		_lead("r", share, HAMMER_HELD)


func _heat() -> Dictionary:
	var coals := Vector3(0.0, 0.6, 0.6)
	var ahead := Vector3(0.0, -0.03, 1.0)
	var side := Vector3(1.0, 0.25, 0.0)
	var over := Vector3(0.7, 0.75, 0.0)
	var out := Vector3(0.17, 0.54, 0.06)
	var inside := Vector3(0.13, 0.51, 0.24)
	var stir := Vector3(0.13, 0.525, 0.19)
	return {"time": 8.2, "calls": [[1.7, _into_fire], [4.6, _stoke], [6.6, func() -> void: _in_fire = false]],
		"lean": [0.0, 0.0, 0.9, 2.0, 1.7, 15.0, 4.2, 15.0, 4.7, 10.0, 5.3, 15.0, 6.6, 15.0, 7.2, 0.0], "drop": [0.0, 0.0, 1.7, 0.02, 6.6, 0.02, 7.2, 0.0],
		"look": [0.0, coals, 6.8, coals, 7.3, Vector3(0.05, 0.85, 0.45), 8.0, Vector3(0.05, 0.85, 0.45)],
		"l": _keys([_row(0.0, CARRY), [0.9, out, ahead, side], [1.7, inside, ahead, side], [4.2, inside, ahead, side], [4.7, stir, ahead, side.lerp(over, 0.5)], [5.3, inside, ahead, over], [6.6, inside, ahead, over], [7.25, out, ahead, side], _row(8.1, CARRY)])}


func _quench() -> Dictionary:
	var water := Vector3(0.0, 0.33, 0.55)
	var side := Vector3(1.0, 0.2, 0.0)
	var dip: Vector3 = PIECES[_at]["dip"]
	var above := Vector3(0.12, 0.6, 0.24)
	var under := Vector3(0.09, 0.47, 0.27)
	var level := Vector3(0.0, 0.1, 1.0)
	var shown := Vector3(0.1, 0.55, 0.2)
	var up := Vector3(-0.5, 0.75, 0.35)
	return {"time": 7.6, "calls": [[1.55, _plunge]],
		"lean": [0.0, 0.0, 1.0, 8.0, 1.6, 26.0, 3.9, 26.0, 4.7, 0.0], "drop": [0.0, 0.0, 1.0, 0.0, 1.6, 0.04, 3.9, 0.04, 4.7, 0.0],
		"look": [0.0, water, 4.1, water, 4.9, Vector3(-0.12, 0.72, 0.32), 7.0, Vector3(-0.12, 0.72, 0.32)],
		"l": _keys([_row(0.0, CARRY), [0.9, above, level, side], [1.15, above, level, side], [1.6, under, dip, side], [2.4, under + Vector3(0.03, 0.0, 0.0), dip, side], [3.2, under + Vector3(-0.02, 0.01, 0.0), dip, side], [3.9, under, dip, side],
			[4.5, above, Vector3(0.0, 0.3, 1.0), side], [5.1, shown, up, Vector3(1.0, 0.0, 0.5)], [5.7, shown, up, Vector3(0.45, 0.2, 1.0)], [6.4, shown, up, Vector3(1.0, 0.0, 0.0)], [6.8, shown, up, Vector3(1.0, 0.0, 0.0)], _row(7.5, CARRY)])}


## At the rack the blade points to his right, over the hooks and down on them
func _at_rack() -> Array[Vector3]:
	return [_peg(), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -PIECES[_at]["edge"])]


func _hang() -> Dictionary:
	var there := _at_rack()
	var peg := there[0]
	var over := peg + Vector3(0.0, 0.05, 0.0)
	var away := over - Vector3(0.0, 0.0, 0.08)
	return {"time": 3.6, "calls": [[1.95, _let_go]], "lean": [0.0, 0.0, 0.5, 4.0, 1.2, _bend(), 2.4, _bend(), 3.2, 0.0], "drop": [0.0, 0.0, 0.5, 0.0, 1.2, _crouch(), 2.4, _crouch(), 3.2, 0.0], "twist": [0.0, 0.0, 0.5, 0.0, 1.2, REACHES, 2.4, REACHES, 3.2, 0.0], "look": [0.0, peg, 3.6, peg],
		"l": _keys([_row(0.0, CARRY), [0.55, SWINGS[0], SWINGS[1], SWINGS[2]], [1.0, away, there[1], there[2]], [1.35, over, there[1], there[2]], [1.75, peg, there[1], there[2]], [2.15, peg, there[1], there[2]], [2.5, peg - Vector3(0.0, 0.0, 0.08), there[1], there[2]], _row(3.5, DOWN)], [0.0, 1.0, 1.9, 1.0, 2.15, 0.0, 3.0, 0.4], _aside())}


func _take() -> Dictionary:
	var there := _at_rack()
	var peg := there[0]
	var over := peg + Vector3(0.0, 0.05, 0.0)
	var away := over - Vector3(0.0, 0.0, 0.08)
	return {"time": 3.9, "calls": [[1.5, _take_in_hand]], "lean": [0.0, 0.0, 0.9, _bend(), 2.1, _bend(), 2.9, 0.0], "drop": [0.0, 0.0, 0.9, _crouch(), 2.1, _crouch(), 2.9, 0.0], "twist": [0.0, 0.0, 0.9, REACHES, 2.1, REACHES, 2.9, 0.0], "look": [0.0, peg, 2.2, peg, 2.7, Vector3(0.1, 0.8, 0.4), 3.9, Vector3(0.1, 0.8, 0.4)],
		"l": _keys([_row(0.0, DOWN), [0.8, peg - Vector3(0.0, 0.0, 0.08), there[1], there[2]], [1.2, peg, there[1], there[2]], [1.55, peg, there[1], there[2]], [1.9, over, there[1], there[2]], [2.3, away, there[1], there[2]], [2.8, SWINGS[0], SWINGS[1], SWINGS[2]], _row(3.5, CARRY)], [0.0, 0.4, 0.7, 0.0, 1.2, 0.0, 1.5, 1.0], _aside())}


## Keeps his sleeve off the blade above the lowest one
func _aside() -> Vector3:
	return Vector3(0.3, -0.8, -1.0) if _at == 0 else Vector3.ZERO


func _bend() -> float:
	return [16.0, 11.0, 15.0][_at]


func _crouch() -> float:
	return [0.06, 0.02, 0.0][_at]


## The finished blade goes down into the straw, raw iron comes out
func _store() -> Dictionary:
	var right := Vector3(-1.0, 0.0, 0.0)
	var above := Vector3(0.13, 0.53, 0.25)
	var on := Vector3(0.12, 0.4, 0.3)
	var under := Vector3(0.12, STRAW, 0.3)
	var there := Vector3(-0.2, 0.36, 0.34)
	var down := Vector3(0.0, 0.8, 0.6)
	return {"time": 5.4, "calls": [[1.75, _rustle], [2.5, _swap], [3.0, _rustle]],
		"lean": [0.0, 0.0, 0.9, 14.0, 1.8, 50.0, 3.1, 50.0, 4.2, 0.0], "drop": [0.0, 0.0, 0.9, 0.02, 1.8, 0.06, 3.1, 0.06, 4.2, 0.0], "look": [0.0, there, 3.4, there, 4.2, Vector3(0.0, 0.7, 0.4), 5.2, Vector3(0.0, 0.7, 0.4)],
		"l": _keys([_row(0.0, CARRY), [0.95, above, right, Vector3.UP], [1.5, on, right, down], [1.95, under, right, down], [2.3, under + Vector3(0.02, 0.0, 0.0), right, down], [2.7, under + Vector3(-0.02, 0.0, 0.0), right, down], [3.1, under, right, down], [3.6, on + Vector3(0.0, 0.06, -0.03), right, down], [4.1, above, right, Vector3.UP], _row(5.0, CARRY)], [0.0, 1.0], Vector3(0.0, 1.6, 0.0))}


func _rustle() -> void:
	_clink(RUSTLE, _held.global_position, -2.0)


func _swap() -> void:
	_raw = true
	heat = 0.0
	_scale[_at] = 1.0
	_clink(hang_sound, _held.global_position, -12.0)


## Leads a hand towards a pose, whatever it was doing
func _lead(side: String, share: float, pose: Array[Vector3], shut := 1.0, on := 1.0) -> void:
	var hand: Dictionary = body.hands[side]
	hand["at"] = (hand["at"] as Vector3).lerp(pose[0], share)
	var way := (hand["way"] as Vector3).normalized()
	var goal := pose[1].normalized()
	hand["way"] = way.lerp(goal, share) if way.distance_to(goal) < 0.01 else way.slerp(goal, share)
	hand["back"] = (hand["back"] as Vector3).lerp(pose[2], share)
	hand["elbow"] = (hand["elbow"] as Vector3).lerp(ELBOW_OUT if side == "r" and _in_hand else Vector3.ZERO, share)
	hand["close"] = lerpf(hand["close"], shut, share)
	hand["on"] = lerpf(hand["on"], on, share) if absf(hand["on"] - on) > 0.01 else on


func _straighten(share: float) -> void:
	for channel: StringName in [&"lean", &"twist", &"drop", &"ahead"]:
		body.set(channel, lerpf(body.get(channel), 0.0, share))
	body.look = Vector3(0.0, 0.75, 1.2)


## Where the blade has to go first when he breaks off, before it is free to swing up
func _way_out() -> Array[Vector3]:
	var hand: Dictionary = body.hands["l"]
	var at: Vector3 = hand["at"]
	match _job:
		&"heat":
			at = Vector3(0.17, 0.54, 0.04)
		&"hang", &"take":
			at = _peg() + Vector3(0.0, 0.07, -0.01 if _clear < 0.2 else -0.1)
		&"quench":
			return [Vector3(0.12, 0.6, 0.24), Vector3(0.0, 0.2, 1.0), hand["back"]]
		&"store":
			at = Vector3(0.13, 0.52, 0.27)
		&"hammer":
			at = ON_ANVIL + Vector3.UP * (_top() + 0.12)
	return [at, hand["way"], hand["back"]]


func _peg() -> Vector3:
	return _npc.global_transform.affine_inverse() * _slot().to_global(Vector3(0.0, (PIECES[_at]["hold"] as float) - (PIECES[_at]["hang"] as float), 0.0))


func _slot() -> Node3D:
	return _forge.get_node("WeaponRack/Slot%d" % (_at + 1))


func _take_in_hand(at_start := false) -> void:
	var piece := _pieces[_at]
	piece.hide()
	_held.mesh = piece.mesh
	_held.material_overlay = _looks[_at]
	for i in piece.mesh.get_surface_count():
		_held.set_surface_override_material(i, piece.get_surface_override_material(i))
	_held.transform = Transform3D(Basis(Vector3.UP, 0.0 if PIECES[_at]["edge"] > 0.0 else PI), Vector3(0.0, -(PIECES[_at]["hold"] as float), 0.0))
	_glow.position = Vector3(0.0, (PIECES[_at]["to"] as float) * 0.6, 0.05)
	_held.show()
	if at_start:
		return
	heat = 0.0
	_clink(hang_sound, _held.global_position, -8.0)


func _let_go() -> void:
	_held.hide()
	_pieces[_at].show()
	heat = 0.0
	_clink(hang_sound, _pieces[_at].global_position, -6.0)


func _into_fire() -> void:
	_in_fire = true
	_stoke()


func _stoke() -> void:
	_burst(_tip(0.4), 1.0)
	_clink(fire_sound, _tip(0.4), -3.0)


func _plunge() -> void:
	_shedding = true
	_clink(plunge_sound, _tip(0.5), -4.0 if heat > STEAMS else -14.0)
	if heat > STEAMS:
		(_forge.get_node(^"SmithTrough/Steam") as GPUParticles3D).restart()


func _on_blow() -> void:
	if _forge != null:
		_burst(_npc.global_transform * _hit_at, clampf(heat * 1.2, 0.15, 1.0))


func _burst(at: Vector3, much: float) -> void:
	_sparks.global_position = at
	_sparks.amount_ratio = much
	_sparks.restart()


func _tip(share: float) -> Vector3:
	return _held.global_transform * Vector3(0.0, lerpf(PIECES[_at]["from"], PIECES[_at]["to"], share), 0.0)


func _clink(sound: AudioStream, at: Vector3, loudness: float) -> void:
	if sound != null:
		Spot.play_at(_npc, sound, at, HEAR, loudness)


func _live(delta: float) -> void:
	if _forge == null:
		return
	var share := 1.0 - exp(-7.0 * delta)
	if not body.live:
		_clear += delta if not _act.is_empty() else 1.0
		_in_fire = _in_fire and _clear < 0.2
		var bent_low := _job in [&"hang", &"take", &"store"]
		_npc.holds_still = _clear < (SWINGS_BY if bent_low else PULLS_OUT)
		var held := _held.visible
		var pose: Array[Vector3] = CARRY.duplicate() if held else DOWN.duplicate()
		if held and _npc.is_talking():
			pose = [Vector3(0.22, 0.54, 0.11), PIECES[_at]["talk"], CARRY[2]]
		if _clear < PULLS_OUT or (_job == &"store" and _clear < SWINGS_BY):
			_lead("l", 1.0 - exp(-11.0 * delta), _way_out())
			if _job == &"store":
				_straighten(1.0 - exp(-10.0 * delta))
		elif _clear < SWINGS_BY and bent_low and held:
			_lead("l", 1.0 - exp(-9.0 * delta), SWINGS)
			_straighten(share)
		else:
			_lead("l", share, pose, 1.0 if held else 0.4)
			_straighten(share)
		_lead("r", share, HAMMER_HELD, 1.0 if _in_hand else 0.0, 1.0 if _in_hand else 0.0)
	else:
		_clear = 0.0
		_npc.holds_still = false
		if is_walking():
			_lead("l", share, CARRY)
			_straighten(share)
		if _job in [&"hammer", &"cooling"] and not is_walking() and not _act.is_empty():
			_use_right(delta)
		else:
			_lead("r", share, HAMMER_HELD if _in_hand else RIGHT_FREE, 1.0 if _in_hand else 0.0, 1.0 if _in_hand or not is_walking() else 0.0)
	if _in_fire:
		heat = minf(heat + GLOWS * delta, 1.0)
		if heat > 0.5:
			_scale[_at] = 1.0
	elif _shedding:
		heat = maxf(heat - delta * 1.1, 0.0)
		_scale[_at] = move_toward(_scale[_at], 0.0, delta * 0.42)
		_shedding = _scale[_at] > 0.0 or heat > 0.0
	else:
		heat = maxf(heat - COOLS * delta, 0.0)
	for i in _looks.size():
		_looks[i].set_shader_parameter(&"heat", heat if i == _at else 0.0)
		_looks[i].set_shader_parameter(&"scale", _scale[i])
	var near_fire := _npc.global_position.distance_to(_place_of(FIRE)) < 0.75
	_light.position = _light.position.lerp(_light_at + LIGHT_ASIDE if near_fire else _light_at, 1.0 - exp(-3.0 * delta))
	_glow.light_energy = smoothstep(0.3, 1.0, heat) * 0.7
	_glow.visible = heat > 0.3
