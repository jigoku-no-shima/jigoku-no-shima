## Top right mission tracker. Slides missions in, ticks off objectives, and sees finished missions out
extends Control

const CURRENT := "Current Mission"
const NEW := "New Mission"
const UPDATED := "Objective Updated"
const COMPLETE := "Mission Complete"

## How far the tracker slides in from the right
const SLIDE := 56.0
const IN_TIME := 0.5
const OUT_TIME := 0.35
const RULE_DELAY := 0.15
const RULE_TIME := 0.6
const HEADER_FADE := 0.18
## Diamond filling and its ring spreading when an objective is done
const FILL_TIME := 0.2
const RING_TIME := 0.6
const TICK_HOLD := 0.35
const COMPLETE_HOLD := 1.4
const OBJECTIVE_FADE := 0.2
## New objective text appears this many characters a second
const TYPE_SPEED := 60.0
const MIN_TYPE_TIME := 0.25
const MAX_TYPE_TIME := 0.9
## Seconds New Mission or Objective Updated stays before Current Mission returns
const NOTE_HOLD := 2.6
const DONE_ALPHA := 0.45

@onready var _lines: Control = $Lines
@onready var _header: Label = $Lines/Header/Label
@onready var _header_mark: TrackerMark = $Lines/Header/Mark
@onready var _title: Label = $Lines/Title
@onready var _objective: Label = $Lines/Objective/Text
@onready var _objective_mark: TrackerMark = $Lines/Objective/Mark

# What the tracker shows once its animation ends
var _shown_id: StringName = &""
var _shown_step := 0
var _drawn_id: StringName = &""
var _drawn_step := 0
# Active missions at the last change, to tell a mission that just started
var _known: Array[StringName] = []
var _first := true
var _tween: Tween

func _ready() -> void:
	hide()
	# Wait for the frame's last change, since finishing one mission starts the next in the same call
	Missions.changed.connect(_refresh, CONNECT_DEFERRED)
	Missions.tracked_changed.connect(_refresh, CONNECT_DEFERRED)
	Inventory.changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh.call_deferred()

func _refresh() -> void:
	var active := Missions.active()
	var id := Missions.tracked()
	var step := Missions.step_number(id) if id != &"" else 0
	var fresh := id != &"" and not _first and not id in _known
	_known = active
	_first = false
	if id == _shown_id and step == _shown_step:
		if id != &"" and id == _drawn_id and step == _drawn_step:
			_draw_objective(id, step)
		return
	var from_id := _shown_id
	var from_step := _shown_step
	_shown_id = id
	_shown_step = step
	if id != from_id and get_tree().paused and not fresh and not Missions.is_done(from_id):
		_settle(id, step)
		return
	_settle(from_id, from_step)
	_tween = create_tween()
	if id == from_id:
		if step > from_step:
			_queue_tick(UPDATED, 0.0)
			_tween.tween_property(_objective, ^"modulate:a", 0.0, OBJECTIVE_FADE)
			_queue_objective(id, step)
			_tween.tween_interval(NOTE_HOLD)
			_queue_header(CURRENT)
		else:
			# Sent back a step, like a failed escort. Just swap the words
			_tween.tween_property(_objective, ^"modulate:a", 0.0, OBJECTIVE_FADE)
			_queue_objective(id, step)
		return
	if from_id != &"":
		if Missions.is_done(from_id):
			_queue_tick(COMPLETE, COMPLETE_HOLD)
		_queue_out()
	if id == &"":
		_tween.tween_callback(hide)
	else:
		_queue_in(id, step, fresh)

## Snap to how the last mission rests, so a change mid-animation starts clean
func _settle(id: StringName, step: int) -> void:
	if _tween:
		_tween.kill()
	_rest(id, step)

## Lay out a mission at rest, with nothing mid-animation. Empty id hides the tracker
func _rest(id: StringName, step: int) -> void:
	visible = id != &""
	_lines.position.x = 0.0
	_lines.modulate.a = 1.0
	_header.text = CURRENT
	_header.modulate.a = 1.0
	_header_mark.grow = 1.0
	_header_mark.ring = 0.0
	_objective.modulate.a = 1.0
	_objective.visible_ratio = 1.0
	_objective_mark.fill = 0.0
	_objective_mark.ring = 0.0
	if id != &"":
		_title.text = Missions.get_mission(id).title
		_draw_objective(id, step)

func _draw_objective(id: StringName, step: int) -> void:
	_drawn_id = id
	_drawn_step = step
	_objective.text = Missions.step_text(id, step)

## Header fades out, changes, and fades back in
func _queue_header(text: String) -> void:
	_tween.tween_property(_header, ^"modulate:a", 0.0, HEADER_FADE)
	_tween.tween_callback(_header.set.bind(&"text", text))
	_tween.tween_property(_header, ^"modulate:a", 1.0, HEADER_FADE)

## Objective diamond fills with a ring spreading from it, the words dim, and the header says why
func _queue_tick(note: String, hold: float) -> void:
	_tween.tween_property(_objective_mark, ^"fill", 1.0, FILL_TIME)
	_tween.parallel().tween_property(_objective_mark, ^"ring", 1.0, RING_TIME).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_header_mark, ^"ring", 1.0, RING_TIME).set_delay(FILL_TIME)
	_tween.parallel().tween_property(_objective, ^"modulate:a", DONE_ALPHA, RING_TIME)
	_tween.parallel().tween_property(_header, ^"modulate:a", 0.0, HEADER_FADE)
	_tween.tween_callback(_header.set.bind(&"text", note))
	_tween.tween_property(_header, ^"modulate:a", 1.0, HEADER_FADE)
	_tween.tween_interval(TICK_HOLD + hold)

## New objective writes itself in left to right
func _queue_objective(id: StringName, step: int) -> void:
	var text := Missions.step_text(id, step)
	_tween.tween_callback(_start_objective.bind(id, step))
	_tween.tween_property(_objective, ^"visible_ratio", 1.0, clampf(text.length() / TYPE_SPEED, MIN_TYPE_TIME, MAX_TYPE_TIME))

func _start_objective(id: StringName, step: int) -> void:
	_draw_objective(id, step)
	_objective.visible_ratio = 0.0
	_objective.modulate.a = 1.0
	_objective_mark.fill = 0.0
	_objective_mark.ring = 0.0

func _queue_out() -> void:
	_tween.tween_property(_lines, ^"position:x", SLIDE, OUT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_lines, ^"modulate:a", 0.0, OUT_TIME)

## Slide in from the right as the header line draws itself out
func _queue_in(id: StringName, step: int, fresh: bool) -> void:
	_tween.tween_callback(_start_in.bind(id, step, NEW if fresh else CURRENT))
	_tween.tween_property(_lines, ^"position:x", 0.0, IN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_lines, ^"modulate:a", 1.0, IN_TIME * 0.7)
	_tween.parallel().tween_property(_header_mark, ^"grow", 1.0, RULE_TIME).set_delay(RULE_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if fresh:
		_tween.tween_interval(NOTE_HOLD)
		_queue_header(CURRENT)

func _start_in(id: StringName, step: int, header: String) -> void:
	_rest(id, step)
	_header.text = header
	_header_mark.grow = 0.0
	_lines.position.x = SLIDE
	_lines.modulate.a = 0.0
