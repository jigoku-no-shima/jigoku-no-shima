extends CanvasLayer

const ROW_SCENE := preload("res://systems/missions/mission_row.tscn")
## Shown in place of steps the player hasn't reached
const AHEAD_TEXT := "???"
const STEP_COLORS := {
	StepMarker.State.DONE: Color(1, 1, 1, 0.45),
	StepMarker.State.CURRENT: Color(1, 1, 1, 1),
	StepMarker.State.AHEAD: Color(1, 1, 1, 0.25),
}
const MARKER_WIDTH := 15.0
const OPEN_TIME := 0.3
const OPEN_RISE := 14.0
const SWAP_TIME := 0.18

@onready var _screen: Control = $Screen
@onready var _column: Control = $Screen/Column
@onready var _scroll: ScrollContainer = $Screen/Column/Body/Scroll
@onready var _active_header: Control = $Screen/Column/Body/Scroll/List/ActiveHeader
@onready var _active_list: VBoxContainer = $Screen/Column/Body/Scroll/List/Active
@onready var _done_gap: Control = $Screen/Column/Body/Scroll/List/DoneGap
@onready var _done_header: Control = $Screen/Column/Body/Scroll/List/DoneHeader
@onready var _done_list: VBoxContainer = $Screen/Column/Body/Scroll/List/Done
@onready var _detail: Control = $Screen/Column/Body/Detail
@onready var _status: Label = $Screen/Column/Body/Detail/Header/Status
@onready var _track: Button = $Screen/Column/Body/Detail/Header/Track
@onready var _name: Label = $Screen/Column/Body/Detail/Name
@onready var _description: Label = $Screen/Column/Body/Detail/Description
@onready var _objectives_header: Control = $Screen/Column/Body/Detail/ObjectivesHeader
@onready var _steps: VBoxContainer = $Screen/Column/Body/Detail/Steps
@onready var _hint: Label = $Screen/Column/Hint

var _rows: Dictionary = {}
var _selected: StringName = &""
var _mouse_mode_before: Input.MouseMode
# Column's resting offsets from the scene, so opening can rise into them
var _column_top: float
var _column_bottom: float
var _open_tween: Tween
var _swap_tween: Tween
var _using_pad: bool = false

func _ready() -> void:
	Missions.changed.connect(_redraw)
	Missions.tracked_changed.connect(_on_tracked_changed)
	Settings.bindings_changed.connect(_show_hint)
	_track.pressed.connect(_on_track_pressed)
	_column_top = _column.offset_top
	_column_bottom = _column.offset_bottom
	_show_hint()
	visible = false

func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_hint()
	if event.is_action_pressed("missions"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif visible:
		MenuFocus.on_input(event, get_viewport())
		if _track.visible and event.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() == _rows[_selected]:
			_track.grab_focus()
			get_viewport().set_input_as_handled()

func _show_hint() -> void:
	var track := "Press %s on a mission, then again to track or untrack it" % ControlsMenu.pad_name(&"ui_accept") if _using_pad else "Click a mission, then Track to follow it"
	_hint.text = "%s   ·   %s or %s to close" % [track, ControlsMenu.button_name(&"missions", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]

## First key press highlights the mission already shown, not the top of the list
func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_viewport().gui_get_focus_owner() != null or not _rows.has(_selected):
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		(_rows[_selected] as Button).grab_focus()
		get_viewport().set_input_as_handled()

func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_selected = Missions.tracked()
	_redraw()
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	Dialogue.shade_hud(true)
	visible = true
	_play_open()
	_scroll_to_selected()

func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	visible = false
	Dialogue.shade_hud(false)
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().set_deferred(&"paused", false)

func _scroll_to_selected() -> void:
	_scroll.scroll_vertical = 0
	await get_tree().process_frame
	if _rows.has(_selected):
		_scroll.ensure_control_visible(_rows[_selected])

## Fade in while the column rises a little into place
func _play_open() -> void:
	if _open_tween:
		_open_tween.kill()
	_screen.modulate.a = 0.0
	_column.offset_top = _column_top + OPEN_RISE
	_column.offset_bottom = _column_bottom + OPEN_RISE
	_open_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_screen, ^"modulate:a", 1.0, OPEN_TIME * 0.6)
	_open_tween.tween_property(_column, ^"offset_top", _column_top, OPEN_TIME)
	_open_tween.tween_property(_column, ^"offset_bottom", _column_bottom, OPEN_TIME)

func _redraw() -> void:
	for list in [_active_list, _done_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	_rows.clear()
	var active := Missions.active()
	var done := Missions.done()
	# Newest finished first, since that's the one the player just did
	done.reverse()
	for id in active:
		_add_row(id, _active_list)
	for id in done:
		_add_row(id, _done_list)
	if not _rows.is_empty():
		_rows.values().front().focus_neighbor_top = ^"."
		_rows.values().back().focus_neighbor_bottom = ^"."
	_active_header.visible = not active.is_empty()
	_done_header.visible = not done.is_empty()
	_done_gap.visible = not active.is_empty() and not done.is_empty()
	var keep := _selected if _rows.has(_selected) else &""
	if keep == &"" and not _rows.is_empty():
		keep = active[0] if not active.is_empty() else done[0]
	_selected = &""
	_show_mission(keep, false)

func _add_row(id: StringName, list: VBoxContainer) -> void:
	var row: MissionRow = ROW_SCENE.instantiate()
	row.text = Missions.get_mission(id).title
	row.done = Missions.is_done(id)
	row.tracked = id == Missions.tracked()
	row.pressed.connect(_show_mission.bind(id))
	row.focus_entered.connect(_show_mission.bind(id))
	list.add_child(row)
	row.focus_neighbor_right = row.get_path_to(_track)
	_rows[id] = row

func _on_track_pressed() -> void:
	if _selected == Missions.tracked():
		Missions.untrack()
	else:
		Missions.track(_selected)

## Move the Tracking label, keeping the list (and keyboard focus) as it is
func _on_tracked_changed() -> void:
	for id in _rows:
		_rows[id].tracked = id == Missions.tracked()
	_fill_detail(_selected)

func _show_mission(id: StringName, animate: bool = true) -> void:
	if id == _selected and id != &"":
		return
	if _rows.has(_selected):
		_rows[_selected].selected = false
	_selected = id
	if _rows.has(id):
		_rows[id].selected = true
		_track.focus_neighbor_left = _track.get_path_to(_rows[id])
	_fill_detail(id)
	if animate:
		_play_swap()

## Fade the new mission's details in, so switching reads as a change
func _play_swap() -> void:
	if _swap_tween:
		_swap_tween.kill()
	_detail.modulate.a = 0.0
	_swap_tween = create_tween()
	_swap_tween.tween_property(_detail, ^"modulate:a", 1.0, SWAP_TIME)

func _fill_detail(id: StringName) -> void:
	for child in _steps.get_children():
		_steps.remove_child(child)
		child.queue_free()
	var mission := Missions.get_mission(id)
	_description.visible = mission != null
	_objectives_header.visible = mission != null
	_track.visible = mission != null and not Missions.is_done(id)
	if mission == null:
		_status.text = ""
		_name.text = "No missions yet"
		return
	var finished := Missions.is_done(id)
	var total := mission.steps.size()
	var reached := Missions.step_number(id)
	_name.text = mission.title
	_description.text = mission.complete_text if finished and mission.complete_text != "" else mission.description
	if finished:
		_status.text = "Complete"
	else:
		var is_tracked := id == Missions.tracked()
		_status.text = "%s   ·   Step %d of %d" % ["Tracking" if is_tracked else "In progress", reached + 1, total]
		_track.text = "Untrack" if is_tracked else "Track"
	for i in total:
		var state := StepMarker.State.AHEAD
		if i < reached:
			state = StepMarker.State.DONE
		elif i == reached:
			state = StepMarker.State.CURRENT
		var text := Missions.step_text(id, i) if state != StepMarker.State.AHEAD else AHEAD_TEXT
		_add_step(text, state, i == 0, i == total - 1, i + 1 <= reached)

func _add_step(text: String, state: StepMarker.State, first: bool, last: bool, lit_below: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	var marker := StepMarker.new()
	marker.custom_minimum_size = Vector2(MARKER_WIDTH, 0)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.state = state
	marker.joins_up = not first
	marker.reach_below = 0.0 if last else float(_steps.get_theme_constant(&"separation"))
	marker.lit_below = lit_below
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override(&"font_color", STEP_COLORS[state])
	row.add_child(marker)
	row.add_child(label)
	_steps.add_child(row)
