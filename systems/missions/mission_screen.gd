extends CanvasLayer

const ROW_SCENE := preload("res://systems/missions/mission_row.tscn")
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]
const DONE_COLOR := Color(0.45, 1.0, 0.45)

@onready var _list: VBoxContainer = $Dim/Panel/Margin/VBox/Body/Scroll/List
@onready var _name: Label = $Dim/Panel/Margin/VBox/Body/Detail/Name
@onready var _description: Label = $Dim/Panel/Margin/VBox/Body/Detail/Description
@onready var _objective: Label = $Dim/Panel/Margin/VBox/Body/Detail/Objective

var _rows: Array[Button] = []
var _mouse_mode_before: Input.MouseMode

func _ready() -> void:
	Missions.changed.connect(_redraw)
	visible = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("missions"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventMouseMotion:
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_viewport().gui_get_focus_owner() != null or _rows.is_empty():
		return
	for action in NAV_ACTIONS:
		if event.is_action_pressed(action):
			_rows[0].grab_focus()
			get_viewport().set_input_as_handled()
			return

func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_redraw()
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true

func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	# Unpause after this frame's input. Escape is also the quit key the player polls
	get_tree().set_deferred(&"paused", false)

func _redraw() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	for id in Missions.active():
		_add_row(id)
	for id in Missions.done():
		_add_row(id)
	if _rows.is_empty():
		_show_mission(&"")
	else:
		_show_mission(Missions.active()[0] if not Missions.active().is_empty() else Missions.done()[0])

func _add_row(id: StringName) -> void:
	var row: Button = ROW_SCENE.instantiate()
	row.text = Missions.get_mission(id).title
	if Missions.is_done(id):
		row.modulate = Color(1, 1, 1, 0.5)
	row.pressed.connect(_show_mission.bind(id))
	row.focus_entered.connect(_show_mission.bind(id))
	_list.add_child(row)
	_rows.append(row)

func _show_mission(id: StringName) -> void:
	if id == &"":
		_name.text = "No missions yet"
		_description.text = ""
		_objective.text = ""
		return
	var mission := Missions.get_mission(id)
	var done := Missions.is_done(id)
	_name.text = mission.title
	_description.text = mission.description
	_objective.text = ("[x]  " if done else "[  ]  ") + mission.objective
	_objective.modulate = DONE_COLOR if done else Color.WHITE
