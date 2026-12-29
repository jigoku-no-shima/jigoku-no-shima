extends Node3D

const WaterFx := preload("res://systems/combat/water_fx.gd")
const FOUL := &"foul_water"
const CLEAN := &"clean_water"
const NIGHT := 2
const FULL := 100000.0
const QUEST := &"foul_water"
const GATE_STEP := 3
const OFF := 10000.0
const SPREAD_SPEED := 11.4
const GROWING := 7.8
const FALL_SECONDS := 0.45
const FALL_LENGTH := 4.0
const CLEAR_SECONDS := 1.4
const MUD_SINKS := 0.4
const MUD_SECONDS := 1.2
const FLOW: Array[Array] = [
	["Paddy1", "", ""], ["Paddy2", "Paddy1", "Pipes/Pipe2"], ["Paddy3", "Paddy2", "Pipes/Pipe1"], ["Paddy4", "Paddy1", "Paddies/Step1"], ["Paddy5", "Paddy4", "Pipes/Pipe3"],
	["Paddy6", "Paddy3", "Paddies/Step2"], ["Paddy7", "Paddy4", "Paddies/Step3"], ["Paddy8", "Paddy5", "Paddies/Step4"], ["Paddy9", "Paddy7", "Paddies/Step5"], ["Paddy10", "Paddy8", "Paddies/Step6"],
]
const NEARLY_FULL := 0.85
const RISE := 0.14
const SPILL_COLOR := Color(0.72, 0.8, 0.78)
const GATE_REACH := 6.2
const PADDLE_REACH := 1.0
const WHEEL_KICK := 2.4

@export var flooded: bool = false:
	set(value):
		flooded = value
		if is_node_ready():
			_show_water()
@export var day_night: Node
@export var water_gate: Node3D
@export var wheel: Node3D
@export var fireflies: GPUParticles3D
@export var dam: Node3D
@export var courses: Array[Path3D] = []
@export var tunnel: Path3D

var _pour: Tween
var _running := false
var _reach := 0.0
var _flood: Tween
var _mud_rest := {}
var _water_rest := {}
var _spills: Array[GPUParticles3D] = []


func _ready() -> void:
	_mark_rims()
	_show_water()
	Missions.changed.connect(_match_quest)
	_match_quest()


func _mark_rims() -> void:
	for mud: CSGPolygon3D in find_children("Mud", "CSGPolygon3D", true, false):
		var look: ShaderMaterial = mud.material.duplicate()
		var rim := PackedVector2Array()
		for corner in mud.polygon:
			var at := mud.to_global(Vector3(corner.x, corner.y, 0.0))
			rim.append(Vector2(at.x, at.z))
		look.set_shader_parameter(&"corners", rim.size())
		look.set_shader_parameter(&"rim", rim)
		mud.material = look


func _match_quest() -> void:
	var past := Missions.step_number(QUEST) > GATE_STEP
	if not _running and flooded != past:
		flooded = past


func _process(_delta: float) -> void:
	fireflies.emitting = flooded and day_night.get(&"phase") == NIGHT


func length() -> float:
	var total := tunnel_length()
	for course in courses:
		total += course.curve.get_baked_length()
	return total


func tunnel_length() -> float:
	return tunnel.curve.get_baked_length() if tunnel != null else 0.0


## How far the water has run before it reaches the start of this course
func start_of(index: int) -> float:
	var total := 0.0
	for i in index:
		total += courses[i].curve.get_baked_length() + tunnel_length()
	return total


func is_underground(left: float) -> bool:
	return left > start_of(1) - tunnel_length() and left < start_of(1)


func wheel_reach() -> float:
	var east := courses[1]
	return start_of(1) + east.curve.get_closest_offset(east.to_local(wheel.global_position)) - PADDLE_REACH


func reach() -> float:
	return _reach


func front_point() -> Vector3:
	return point_at(_reach)


func point_at(left: float) -> Vector3:
	for i in courses.size():
		var course := courses[i]
		var along := course.curve.get_baked_length()
		if left <= along or i == courses.size() - 1:
			return course.to_global(course.curve.sample_baked(clampf(left, 0.0, along)))
		left -= along
		if left <= tunnel_length():
			return tunnel.to_global(tunnel.curve.sample_baked(left))
		left -= tunnel_length()
	return global_position


func release() -> void:
	_running = true
	process_mode = PROCESS_MODE_ALWAYS
	water_gate.set(&"open", true)
	_run_down(GATE_REACH)
	if dam != null:
		dam.hide()
	for course in courses:
		course.show()


func run_to(reach: float) -> void:
	_run_down(reach)


## Water comes to every field in turn, and the rice turns green behind it.
func fill() -> void:
	_flood = create_tween().set_parallel()
	var plan := _plan_fill()
	for step: Array in FLOW:
		var paddy: Node3D = get_node("Paddies/" + String(step[0]))
		var water := paddy.get_node(^"Water") as CSGPolygon3D
		var from: Vector2 = plan[step[0]]["from"]
		var far: float = plan[step[0]]["far"]
		var start: float = plan[step[0]]["start"]
		var seconds := (far + GROWING) / SPREAD_SPEED
		var parts := _parts(paddy)
		_tell(parts, &"inflow", from)
		_tell(parts, &"spread", 0.0)
		water.set_instance_shader_parameter(&"thick", 1.0)
		var level := water.position.y
		_water_rest[water] = level
		water.position.y = level - RISE
		water.show()
		(paddy.get_node(^"GreenRice") as Node3D).show()
		_flood.tween_method(_spread_to.bind(parts), 0.0, far + GROWING, seconds).set_delay(start)
		_flood.tween_property(water, ^"position:y", level, far / SPREAD_SPEED + 0.3).set_delay(start)
		var mud := paddy.get_node(^"Mud") as Node3D
		_mud_rest[mud] = mud.position.y
		_flood.tween_property(mud, ^"position:y", mud.position.y - MUD_SINKS, MUD_SECONDS).set_delay(start + seconds - MUD_SECONDS).set_trans(Tween.TRANS_SINE)
		if String(step[2]).begins_with("Pipes"):
			_flood.tween_callback(get_node(String(step[2])).start).set_delay(start)
		_flood.tween_callback(_spill.bind(Vector3(from.x, water.global_position.y, from.y), String(step[2]).begins_with("Pipes"))).set_delay(start)
		if String(step[2]).begins_with("Paddies"):
			var fall: Node3D = get_node(String(step[2]))
			_tell([fall.get_node(^"Water")], &"front", 0.0)
			fall.show()
			_flood.tween_method(_fall_to.bind(fall.get_node(^"Water")), 0.0, FALL_LENGTH, FALL_SECONDS).set_delay(maxf(start - FALL_SECONDS * 0.6, 0.0))
	_flood.chain().tween_callback(finish_fill)


func _plan_fill() -> Dictionary:
	var plan := {}
	for step: Array in FLOW:
		var water := get_node("Paddies/%s/Water" % step[0]) as CSGPolygon3D
		var from := _inflow(String(step[2]))
		var start := 0.0
		if String(step[1]) != "":
			var before: Dictionary = plan[step[1]]
			start = float(before["start"]) + float(before["far"]) / SPREAD_SPEED * NEARLY_FULL + FALL_SECONDS * 0.6
		plan[step[0]] = {"from": from, "far": _farthest(water, from), "start": start}
	return plan


func fill_seconds() -> float:
	var longest := 0.0
	for one: Dictionary in _plan_fill().values():
		longest = maxf(longest, float(one["start"]) + (float(one["far"]) + GROWING) / SPREAD_SPEED)
	return longest


func _spill(at: Vector3, from_pipe: bool) -> void:
	var foam := WaterFx.spray(SPILL_COLOR, 60, 0.55, Vector3.UP, 40.0, Vector2(0.6, 2.4), 0.14 if from_pipe else 0.3, 0.7)
	foam.process_mode = PROCESS_MODE_ALWAYS
	add_child(foam)
	foam.global_position = at
	foam.emitting = true
	_spills.append(foam)


func _farthest(water: CSGPolygon3D, from: Vector2) -> float:
	var far := 0.0
	for corner in water.polygon:
		far = maxf(far, Vector2(water.global_position.x + corner.x, water.global_position.z - corner.y).distance_to(from))
	return far


func finish_fill() -> void:
	for tween: Tween in [_flood, _pour]:
		if tween != null:
			tween.kill()
	flooded = true
	for mud: Node3D in _mud_rest:
		mud.position.y = _mud_rest[mud]
	_mud_rest.clear()
	for water: Node3D in _water_rest:
		water.position.y = _water_rest[water]
	_water_rest.clear()
	for foam in _spills:
		foam.emitting = false
		var rest := foam.create_tween()
		rest.tween_interval(1.0)
		rest.tween_callback(foam.queue_free)
	_spills.clear()
	for step: Array in FLOW:
		var paddy := get_node("Paddies/" + String(step[0]))
		var water := paddy.get_node(^"Water") as GeometryInstance3D
		_tell(_parts(paddy), &"spread", OFF)
		_tell([paddy.get_node(^"Mud")], &"spread", -OFF)
		var clear := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		clear.tween_property(water, ^"instance_shader_parameters/thick", 0.0, CLEAR_SECONDS)
	for fall in get_node(^"Paddies").get_children():
		if String(fall.name).begins_with("Step"):
			_tell([fall.get_node(^"Water")], &"front", FULL)
	_end_run()


func _inflow(source: String) -> Vector2:
	var from := point_at(length())
	if source.begins_with("Pipes"):
		from = (get_node(source + "/Mouth") as Node3D).global_position
	elif source != "":
		var fall := get_node(source) as Path3D
		from = fall.to_global(fall.curve.sample_baked(fall.curve.get_baked_length()))
	return Vector2(from.x, from.z)


func _parts(paddy: Node) -> Array:
	return [paddy.get_node(^"Water"), paddy.get_node(^"Mud")] + paddy.get_node(^"GreenRice").find_children("*", "GeometryInstance3D", true, false) + paddy.get_node(^"DryRice").find_children("*", "GeometryInstance3D", true, false)


func _spread_to(reach_now: float, parts: Array) -> void:
	_tell(parts, &"spread", reach_now)


func _fall_to(reach_now: float, water: GeometryInstance3D) -> void:
	water.set_instance_shader_parameter(&"front", reach_now)


func _tell(parts: Array, what: StringName, value: Variant) -> void:
	for part: GeometryInstance3D in parts:
		part.set_instance_shader_parameter(what, value)


func _end_run() -> void:
	_running = false
	process_mode = PROCESS_MODE_INHERIT


func pour(seconds: float) -> Tween:
	release()
	if _pour != null:
		_pour.kill()
	_pour = create_tween()
	_pour.tween_method(_run_down, GATE_REACH, length(), seconds)
	_pour.tween_callback(set.bind(&"flooded", true))
	_pour.tween_callback(_end_run)
	return _pour


func _run_down(reach: float) -> void:
	_reach = reach
	if reach >= wheel_reach() and not wheel.get(&"turning"):
		wheel.kick(WHEEL_KICK)
	for course in courses:
		_set_front(course, reach)
		reach -= course.curve.get_baked_length() + tunnel_length()


func churn(amount: float) -> void:
	(courses[0].get_node(^"Water") as GeometryInstance3D).set_instance_shader_parameter(&"rush", amount)


func _set_front(course: Path3D, front: float) -> void:
	(course.get_node(^"Water") as GeometryInstance3D).set_instance_shader_parameter(&"front", front)


func _show_water() -> void:
	for course in courses:
		_set_front(course, FULL)
	water_gate.set(&"open", flooded)
	wheel.set(&"turning", flooded)
	for pipe in get_node(^"Pipes").get_children():
		pipe.set(&"running", flooded)
	for node: Node3D in _mine(FOUL):
		node.visible = not flooded
	for node: Node3D in _mine(CLEAN):
		node.visible = flooded
		node.process_mode = PROCESS_MODE_INHERIT if flooded else PROCESS_MODE_DISABLED


func _mine(group: StringName) -> Array[Node]:
	return get_tree().get_nodes_in_group(group).filter(func(node: Node) -> bool: return node.owner == owner)
