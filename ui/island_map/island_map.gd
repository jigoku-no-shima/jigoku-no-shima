extends CanvasLayer

const Island := preload("res://ui/travel/island_painting.gd")
const TravelMark := preload("res://ui/travel/travel_mark.gd")
const SHRINES := &"shrine"
const NAMES := {
	&"shore": "Shore",
	&"village": "Village",
	&"forest": "Forest",
	&"pass": "Mountain Pass",
	&"cave": "Cave",
	&"summit_path": "Summit Path",
	&"summit": "Summit",
}
const CLOUDS := {
	&"forest": Vector4(142, 215, 142, 124),
	&"pass": Vector4(352, 238, 170, 63),
	&"cave": Vector4(418, 178, 158, 68),
	&"summit_path": Vector4(268, 116, 158, 80),
	&"summit": Vector4(412, 82, 172, 88),
}
const FINISHED_IN := {
	&"lost_kairi": &"forest",
	&"the_seal": &"pass",
	&"warden": &"cave",
	&"jigoku_no_shima": &"summit",
}
const LOW := 12.0
const AREA_REACH := 40.0
const BODY := Vector3(0, 0.9, 0)
const LOOK_TIME := 0.5
const BURN_DELAY := 0.35
const BURN_TIME := 1.5
const BURN_SEEN := 0.5
const ARROW: Array[Vector2] = [Vector2(12, 0), Vector2(-9, 8.5), Vector2(-5, 0), Vector2(-9, -8.5)]
const DIAMOND := 6.5
const OUTLINE := 2.5
const INK := Color(0.02, 0.03, 0.04)
const PULSE_TIME := 1.8
const APART := 26.0
const CAVE_ALPHA := 0.6
const WORDS_GAP := Vector2(-8, 6)

@onready var _screen: Control = $Screen
@onready var _body: Control = $Screen/Body
@onready var _island: Island = $Screen/Body/Island
@onready var _marker: Control = $Screen/Body/Island/Marker
@onready var _name: Label = $Screen/Body/Words/Name
@onready var _inside: Label = $Screen/Body/Words/Inside
@onready var _step: Label = $Screen/Body/Words/Step
@onready var _hint: Label = $Screen/Body/Hint
@onready var _waypoint: Node = $"../Waypoint"
@onready var _village: Area3D = $"../Map/BiomeMusic/Village"
@onready var _forest: Area3D = $"../Map/Forest/Mood"
@onready var _pass: Area3D = $"../Map/Pass/Mood"
@onready var _cave: Area3D = $"../Map/Cave/Darkness"
@onready var _heights: Area3D = $"../Map/Summit/Mood"
@onready var _arena: Node3D = $"../Map/Summit/EnmaArena/Shape"
@onready var _gate: Node3D = $"../Map/Summit/Gate"

var _player: Player
var _area := &"shore"
var _visited: Array[StringName] = []
var _burned: Array[StringName] = []
var _look_wait := LOOK_TIME
var _time := 0.0
var _using_pad := false
var _open_tween: Tween
var _burn_tween: Tween


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_marker.draw.connect(_draw_marker)
	Settings.bindings_changed.connect(_show_hint)
	_show_hint()
	visible = false
	Save.register("island_map", self)


func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_hint()
	if visible and (event.is_action_pressed(&"island_map") or event.is_action_pressed(&"ui_cancel")):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"island_map") and _can_open():
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_marker.queue_redraw()
		return
	_look_wait -= delta
	if _look_wait <= 0.0 and not get_tree().paused:
		_look_wait = LOOK_TIME
		_look_around()


func open() -> void:
	if not _can_open():
		return
	_look_around()
	_show_words()
	_show_gates()
	_show_clouds()
	_island.paint.set_shader_parameter(&"here", Island.map_point(_player.global_position))
	get_tree().paused = true
	Dialogue.shade_hud(true)
	visible = true
	_open_tween = MenuFocus.play_open(_open_tween, _screen, _body)


func close() -> void:
	if not visible:
		return
	if _burn_tween:
		_burn_tween.kill()
	visible = false
	Dialogue.shade_hud(false)
	get_tree().set_deferred(&"paused", false)


func area_at(point: Vector3) -> StringName:
	var body := point + BODY
	if _gap(_cave, body) <= 0.0:
		return &"cave"
	if body.y < LOW:
		if _gap(_village, body) <= 0.0:
			return &"village"
		return &"forest" if _gap(_forest, body) <= 0.0 else &"shore"
	var gaps := {&"forest": _gap(_forest, body), &"pass": _gap(_pass, body), &"summit_path": _gap(_heights, body)}
	var gap: float = gaps.values().min()
	if gap > AREA_REACH:
		return &"shore"
	var nearest: StringName = gaps.find_key(gap)
	if nearest == &"summit_path" and _flat(point - _arena.global_position) < _flat(_gate.global_position - _arena.global_position):
		return &"summit"
	return nearest


func save_state() -> Dictionary:
	return {"visited": _visited.map(func(id: StringName) -> String: return String(id)), "burned": _burned.map(func(id: StringName) -> String: return String(id))}


func load_state(data: Dictionary) -> void:
	_visited.clear()
	_burned.clear()
	for id: String in data.get("visited", []):
		_visited.append(StringName(id))
	for id: String in data.get("burned", []):
		_burned.append(StringName(id))
	if data.is_empty():
		_count_old_progress.call_deferred()


func _count_old_progress() -> void:
	var seen: Array[StringName] = [area_at(_player.global_position)]
	if _player.has_checkpoint():
		seen.append(area_at(_player.respawn_position()))
	for shrine: Node3D in _prayed():
		seen.append(area_at(shrine.global_position))
	for mission: StringName in FINISHED_IN:
		if Missions.is_done(mission):
			seen.append(FINISHED_IN[mission])
	var route := CLOUDS.keys()
	var reached := -1
	for id in seen:
		reached = maxi(reached, route.find(id))
	_visited.assign(route.slice(0, reached + 1))
	_burned.assign(_visited)


func _can_open() -> bool:
	return not visible and not Dialogue.active and not get_tree().paused


func _look_around() -> void:
	if not _player.is_on_floor():
		return
	_area = area_at(_player.global_position)
	if CLOUDS.has(_area) and _area not in _visited:
		_visited.append(_area)


func _prayed() -> Array[Node]:
	return get_tree().get_nodes_in_group(SHRINES).filter(func(shrine: Node) -> bool: return _player.has_prayed_at(shrine.shrine_id))


func _gap(area: Area3D, point: Vector3) -> float:
	var nearest := INF
	for child in area.get_children():
		var place := child as CollisionShape3D
		if place == null:
			continue
		var local := place.global_transform.affine_inverse() * point
		var off := Vector3.ZERO
		if place.shape is BoxShape3D:
			off = (local.abs() - place.shape.size / 2.0).max(Vector3.ZERO)
		elif place.shape is CylinderShape3D:
			off = Vector3(maxf(_flat(local) - place.shape.radius, 0.0), maxf(absf(local.y) - place.shape.height / 2.0, 0.0), 0.0)
		nearest = minf(nearest, off.length())
	return nearest


func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


func _show_words() -> void:
	var mission := Missions.tracked()
	_name.text = NAMES[_area]
	_inside.visible = _area == &"cave"
	_step.visible = mission != &""
	if mission != &"":
		_step.text = Missions.step_text(mission, Missions.step_number(mission))


func _show_hint() -> void:
	_hint.text = "%s or %s to close" % [ControlsMenu.button_name(&"island_map", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]


func _show_gates() -> void:
	for mark in _island.marks.get_children():
		_island.marks.remove_child(mark)
		mark.queue_free()
	for shrine: Node3D in _prayed():
		_island.add_mark(shrine, TravelMark.Kind.LIT, shrine.place_name)


func _show_clouds() -> void:
	var veiled := CLOUDS.keys().filter(func(id: StringName) -> bool: return id not in _burned)
	_island.show_clouds(PackedVector4Array(veiled.map(func(id: StringName) -> Vector4: return CLOUDS[id])))
	_burn(0.0, veiled)
	if veiled.any(func(id: StringName) -> bool: return id in _visited):
		_burn_tween = create_tween()
		_burn_tween.tween_method(_burn.bind(veiled), 0.0, 1.0, BURN_TIME).set_delay(BURN_DELAY)


func _burn(amount: float, veiled: Array) -> void:
	_island.burn_clouds(PackedFloat32Array(veiled.map(func(id: StringName) -> float: return amount if id in _visited else 0.0)))
	if amount < BURN_SEEN:
		return
	for id: StringName in veiled:
		if id in _visited and id not in _burned:
			_burned.append(id)


func _draw_marker() -> void:
	var here := _island.spot(_player.global_position)
	var target: Node3D = _waypoint.target()
	var goal := here if target == null else _beside(_island.spot(target.global_position), here)
	for mark: Control in _island.marks.get_children():
		var words := Rect2(mark.position + WORDS_GAP, mark.size - WORDS_GAP * 2.0)
		mark.self_modulate.a = 0.0 if words.has_point(here) or words.has_point(goal) else 1.0
	if target != null:
		_draw_diamond(goal)
	var ahead := -_player.armature.global_basis.z
	var turn := Transform2D(Vector2(ahead.x, ahead.z * Island.MAP_FLAT).angle(), here)
	_draw_solid(turn * PackedVector2Array(ARROW), Color(1, 1, 1, CAVE_ALPHA if _area == &"cave" else 1.0))


func _draw_diamond(at: Vector2) -> void:
	var pulse := fmod(_time / PULSE_TIME, 1.0)
	_marker.draw_polyline(StepMarker.diamond(at, DIAMOND * lerpf(1.0, 2.6, ease(pulse, 0.4))), Color(StepMarker.PULSE_COLOR, 0.9 * (1.0 - pulse)), 1.5, true)
	_draw_solid(StepMarker.diamond(at, DIAMOND).slice(0, 4), Color.WHITE)


func _draw_solid(points: PackedVector2Array, color: Color) -> void:
	for outline in Geometry2D.offset_polygon(points, OUTLINE):
		_marker.draw_colored_polygon(outline, Color(INK, color.a))
	_marker.draw_colored_polygon(points, color)
	points.append(points[0])
	_marker.draw_polyline(points, color, 0.8, true)


func _beside(goal: Vector2, here: Vector2) -> Vector2:
	var way := goal - here
	if way.length() >= APART:
		return goal
	return here + (way.normalized() if way.length() > 1.0 else Vector2.UP) * APART
