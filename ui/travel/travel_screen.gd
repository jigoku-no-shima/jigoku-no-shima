extends CanvasLayer

signal chosen(shrine: Node3D)
signal closed

const Island := preload("res://ui/travel/island_painting.gd")
const TravelMark := preload("res://ui/travel/travel_mark.gd")
const INK_BACK := preload("res://ui/hud/ink_back.gd")
const UNKNOWN_TEXT := "???"
const PLACES := {
	&"village": "The heart of the village, close to the well and the elder's house.",
	&"forest": "A quiet stone beside the forest trail, under the tall cedars.",
	&"pass": "The camp past the thorns, high up between the cliffs.",
	&"cave": "Just inside the cave, where blue fires drift in the dark.",
	&"summit_path": "Out in the open air again, on the last climb to the top.",
}
const STEP_COLORS := {
	StepMarker.State.DONE: Color(1, 1, 1, 0.72),
	StepMarker.State.CURRENT: Color(1, 1, 1),
	StepMarker.State.AHEAD: Color(1, 1, 1, 0.25),
}
const MARKER_WIDTH := 15.0
const OPEN_TIME := 0.85
const MARKS_DELAY := 0.3
const MARKS_TIME := 0.35
const SWAP_TIME := 0.18
const RUN_TIME := 0.4
const TRIP_LEAD := 0.45
const TRIP_TIME := 0.85
const TRIP_ZOOM := 2.8
const SIDES := {
	SIDE_LEFT: Vector2.LEFT, SIDE_TOP: Vector2.UP, SIDE_RIGHT: Vector2.RIGHT, SIDE_BOTTOM: Vector2.DOWN,
}

@onready var _screen: Control = $Screen
@onready var _column: Control = $Screen/Column
@onready var _canvas: Island = $Screen/Column/Body/Map/Canvas
@onready var _painting: ShaderMaterial = $Screen/Column/Body/Map/Canvas/Painting.material
@onready var _fire: ShaderMaterial = $Screen/Column/Body/Map/Canvas/Fire.material
@onready var _marks: Control = $Screen/Column/Body/Map/Canvas/Marks
@onready var _detail: Control = $Screen/Column/Body/Detail
@onready var _status: Label = $Screen/Column/Body/Detail/Status
@onready var _name: Label = $Screen/Column/Body/Detail/Name
@onready var _description: Label = $Screen/Column/Body/Detail/Description
@onready var _route: VBoxContainer = $Screen/Column/Body/Detail/Route
@onready var _hint: Label = $Screen/Column/Hint

var _selected: TravelMark
var _climb: Array[TravelMark] = []
var _using_pad := false
var _leaving := false
var _mouse_mode_before: Input.MouseMode
var _open_tween: Tween
var _swap_tween: Tween
var _run_tween: Tween


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _leaving:
		get_viewport().set_input_as_handled()
		return
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_hint()
	if event.is_action_pressed("drop") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var pointer := MenuFocus._pointer
	MenuFocus.on_input(event, get_viewport())
	if get_viewport().gui_get_focus_owner() != null:
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		_selected.grab_focus()
	elif event is InputEventMouseMotion and MenuFocus._pointer != pointer:
		_selected.keys_lead = false
		_follow_mouse.call_deferred()


func _follow_mouse() -> void:
	var under := get_viewport().gui_get_hovered_control() as TravelMark
	if under != null and get_viewport().gui_get_focus_owner() == null:
		_select(under)


func open(from: Node3D, places: Array[Node], shrines: Array[Node], using_pad: bool) -> void:
	_using_pad = using_pad
	_show_hint()
	_add_marks(from, places, shrines)
	_status.text = "%d of %d shrines unlocked" % [places.size() + 1, shrines.size()]
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	Dialogue.shade_hud(true)
	visible = true
	_play_open()


func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	Dialogue.shade_hud(false)
	get_tree().set_deferred(&"paused", false)
	closed.emit()
	queue_free()


func _add_marks(from: Node3D, places: Array[Node], shrines: Array[Node]) -> void:
	var clouds := PackedVector4Array()
	var open_marks: Array[TravelMark] = []
	for shrine: Node3D in shrines:
		var at := _canvas.spot(shrine.global_position)
		var mark: TravelMark
		if shrine == from:
			mark = _canvas.add_mark(shrine, TravelMark.Kind.HERE, shrine.place_name)
			_painting.set_shader_parameter(&"here", at + Island.GATE_MIDDLE)
			_fire.set_shader_parameter(&"from", at + Island.GATE_MIDDLE)
		elif shrine in places:
			mark = _canvas.add_mark(shrine, TravelMark.Kind.OPEN, shrine.place_name)
			mark.mouse_entered.connect(_select.bind(mark))
			mark.focus_entered.connect(_select.bind(mark))
			mark.pressed.connect(_travel.bind(mark))
			open_marks.append(mark)
		else:
			mark = _canvas.add_mark(shrine, TravelMark.Kind.UNKNOWN, UNKNOWN_TEXT)
			clouds.append(Island.cloud_at(shrine))
		_climb.append(mark)
	_canvas.show_clouds(clouds)
	_climb.sort_custom(func(a: TravelMark, b: TravelMark) -> bool: return a.shrine.global_position.y < b.shrine.global_position.y)
	_link(open_marks)
	open_marks.sort_custom(func(a: TravelMark, b: TravelMark) -> bool: return a.shrine.global_position.distance_to(from.global_position) < b.shrine.global_position.distance_to(from.global_position))
	_select(open_marks[0], false)
	_selected.keys_lead = true


func _link(marks: Array[TravelMark]) -> void:
	for mark in marks:
		for side: Side in SIDES:
			mark.set_focus_neighbor(side, mark.get_path_to(_neighbor(mark, marks, SIDES[side])))


func _neighbor(mark: TravelMark, marks: Array[TravelMark], way: Vector2) -> TravelMark:
	var best := mark
	var best_cost := INF
	for other in marks:
		var step := _canvas.spot(other.shrine.global_position) - _canvas.spot(mark.shrine.global_position)
		var ahead := step.dot(way)
		var aside := absf(step.dot(way.orthogonal()))
		if other == mark or ahead <= aside * 0.3:
			continue
		var cost := ahead + aside * 2.0
		if cost < best_cost:
			best_cost = cost
			best = other
	return best


func _select(mark: TravelMark, animate: bool = true) -> void:
	if mark == _selected or _leaving:
		return
	if _selected != null:
		_selected.selected = false
		_selected.keys_lead = false
	_selected = mark
	mark.selected = true
	mark.move_to_front()
	_name.text = mark.shrine.place_name
	_description.text = PLACES.get(mark.shrine.shrine_id, "")
	_fill_route()
	_run_fire(_canvas.spot(mark.shrine.global_position) + Island.GATE_MIDDLE, 0.0 if animate else MARKS_DELAY + MARKS_TIME)
	if animate:
		_play_swap()


func _fill_route() -> void:
	for child in _route.get_children():
		_route.remove_child(child)
		child.queue_free()
	for i in _climb.size():
		var mark := _climb[i]
		var last := i == _climb.size() - 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		var marker := StepMarker.new()
		marker.custom_minimum_size = Vector2(MARKER_WIDTH, 0)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.state = _step_state(mark)
		marker.joins_up = i > 0
		marker.reach_below = 0.0 if last else float(_route.get_theme_constant(&"separation"))
		marker.lit_below = not last and _climb[i + 1].kind != TravelMark.Kind.UNKNOWN
		var label := Label.new()
		label.text = mark.text
		label.add_theme_color_override(&"font_color", STEP_COLORS[marker.state])
		if mark == _selected:
			label.add_child(_route_ink(label))
		row.add_child(marker)
		row.add_child(label)
		_route.add_child(row)


## The chosen shrine burns, as the tracked mission does
func _route_ink(label: Label) -> Control:
	var ink := INK_BACK.new()
	ink.words = label
	ink.left = 11.0
	ink.right = 14.0
	ink.tall = 30.0
	ink.fill = 1.0
	ink.paint = OptionPicker.PAINT
	ink.show_behind_parent = true
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.set_instance_shader_parameter(&"fire", 1.0)
	return ink


func _step_state(mark: TravelMark) -> StepMarker.State:
	if mark == _selected:
		return StepMarker.State.CURRENT
	return StepMarker.State.AHEAD if mark.kind == TravelMark.Kind.UNKNOWN else StepMarker.State.DONE


func _run_fire(to: Vector2, delay: float) -> void:
	var from: Vector2 = _fire.get_shader_parameter(&"from")
	_fire.set_shader_parameter(&"to", to)
	_fire.set_shader_parameter(&"lift", 10.0 + from.distance_to(to) * 0.16)
	_fire.set_shader_parameter(&"reach", 0.0)
	_painting.set_shader_parameter(&"goal", to)
	_painting.set_shader_parameter(&"goal_light", 0.0)
	if _run_tween:
		_run_tween.kill()
	_run_tween = create_tween()
	_run_tween.tween_property(_fire, ^"shader_parameter/reach", 1.0, RUN_TIME).set_trans(Tween.TRANS_SINE).set_delay(delay)
	_run_tween.tween_property(_painting, ^"shader_parameter/goal_light", 1.0, SWAP_TIME)


func _travel(mark: TravelMark) -> void:
	_select(mark)
	_leaving = true
	get_viewport().gui_release_focus()
	var spot := _canvas.spot(mark.shrine.global_position) + Island.GATE_MIDDLE
	var middle := _canvas.get_parent_control().get_global_transform().affine_inverse() * (_screen.size / 2.0)
	if _swap_tween:
		_swap_tween.kill()
	var trip := create_tween().set_parallel()
	for part: CanvasItem in [_detail, _hint, $Screen/Column/Title, $Screen/Column/Rule, $Screen/Column/Body/Divider]:
		trip.tween_property(part, ^"modulate:a", 0.0, TRIP_LEAD * 0.6)
	for other: TravelMark in _marks.get_children():
		if other != mark:
			trip.tween_property(other, ^"modulate:a", 0.0, TRIP_LEAD * 0.6)
	trip.tween_property(mark, ^"self_modulate:a", 0.0, TRIP_LEAD * 0.6)
	trip.tween_property(_fire, ^"shader_parameter/flare", 1.0, TRIP_LEAD)
	trip.tween_property(_canvas, ^"scale", Vector2.ONE * TRIP_ZOOM, TRIP_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	trip.tween_property(_canvas, ^"position", middle - spot * TRIP_ZOOM, TRIP_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	trip.tween_callback(chosen.emit.bind(mark.shrine)).set_delay(TRIP_LEAD)


func _show_hint() -> void:
	var travel := "%s to travel" % ControlsMenu.pad_name(&"ui_accept") if _using_pad else "Click a shrine or press %s to travel" % ControlsMenu.key_name(&"ui_accept")
	var keys := PackedStringArray([ControlsMenu.button_name(&"drop", _using_pad)])
	var cancel := ControlsMenu.button_name(&"ui_cancel", _using_pad)
	if cancel not in keys:
		keys.append(cancel)
	_hint.text = "%s   ·   %s to close" % [travel, " or ".join(keys)]


func _play_open() -> void:
	_open_tween = MenuFocus.play_open(_open_tween, _screen, _column)
	for part: CanvasItem in [_marks, $Screen/Column/Body/Map/Canvas/Fire]:
		part.modulate.a = 0.0
		_open_tween.tween_property(part, ^"modulate:a", 1.0, MARKS_TIME).set_delay(MARKS_DELAY)
	_painting.set_shader_parameter(&"open", 0.0)
	_open_tween.tween_property(_painting, ^"shader_parameter/open", 1.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_swap() -> void:
	if _swap_tween:
		_swap_tween.kill()
	_detail.modulate.a = 0.0
	_swap_tween = create_tween()
	_swap_tween.tween_property(_detail, ^"modulate:a", 1.0, SWAP_TIME)
