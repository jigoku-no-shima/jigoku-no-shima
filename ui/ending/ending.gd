extends CanvasLayer

const FINAL_MISSION := &"the_truth"
const STAGE := preload("res://ui/ending/ending_stage.gd")
const OPENING := preload("res://ui/opening/opening.gd")
const KAZUO := &"kazuo"
const KAZUO_RANGE := 12.0
const BAR_HEIGHT := 64.0
const BAR_SECONDS := 0.6
const SKIP_SHOWN := 2.5
const BLACK_SECONDS := 0.4
const TITLE_SECONDS := 2.2
const TITLE_HOLD := 3.0
const CREDITS_FADE := 0.6
const LIVE_LOOK := {&"blur": -4.0, &"brightness": 0.9, &"saturation": 1.0}

@export var calm_seconds: float = 0.6
@export var fade_seconds: float = 1.2
@export var hold_seconds: float = 1.0

@onready var _top: Control = $Top
@onready var _bottom: Control = $Bottom
@onready var _skip: Label = $Skip
@onready var _fill: Control = $Skip/Fill
@onready var _black: ColorRect = $Black
@onready var _screen: Control = $Screen
@onready var _blur: ShaderMaterial = $Screen/Blur.material
@onready var _column: Control = $Screen/Column
@onready var _credits: Credits = $Screen/Credits

var _armed := false
var _waiting := false
var _calm := 0.0
var _mouse_mode_before: Input.MouseMode
var _stage: STAGE
var _clock := 0.0
var _playing := false
var _leaving := false
var _skipping := false
var _skip_armed := false
var _held := 0.0
var _skip_left := 0.0
var _using_pad := false
var _hidden: Array[CanvasLayer] = []
var _rest_look: Dictionary = {}
var _title_tween: Tween

func _ready() -> void:
	_screen.hide()
	_set_bars(0.0)
	_credits.closed.connect(_close)
	Missions.changed.connect(_check)
	_arm.call_deferred()

func _arm() -> void:
	_armed = not Missions.is_done(FINAL_MISSION)

func _check() -> void:
	if _armed and Missions.is_done(FINAL_MISSION):
		_armed = false
		_waiting = not _start_stage()

func _process(delta: float) -> void:
	if _stage != null:
		_run_stage(minf(delta, 0.1))
	if not _waiting:
		return
	if get_tree().paused or Dialogue.active:
		_calm = 0.0
		return
	_calm += delta
	if _calm >= calm_seconds:
		_waiting = false
		_open()

func _input(event: InputEvent) -> void:
	if _playing or _leaving:
		_using_pad = ControlsMenu.pad_used(event, _using_pad)
		if event.is_pressed() and _playing:
			_skip_left = SKIP_SHOWN
		get_viewport().set_input_as_handled()
		return
	if not _screen.visible or _credits.visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		_show_credits()
		get_viewport().set_input_as_handled()

func _open() -> void:
	_mouse_mode_before = Input.get_mouse_mode()
	get_tree().paused = true
	_show_title(fade_seconds)

func _show_title(seconds: float) -> void:
	_screen.modulate.a = 0.0
	_screen.show()
	_title_tween = create_tween()
	_title_tween.tween_property(_screen, ^"modulate:a", 1.0, seconds)
	_title_tween.tween_interval(TITLE_HOLD)
	_title_tween.tween_callback(_show_credits)

func _show_credits() -> void:
	_title_tween.kill()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_credits.open("Keep Exploring")
	_credits.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_column, ^"modulate:a", 0.0, CREDITS_FADE)
	tween.parallel().tween_property(_screen, ^"modulate:a", 1.0, CREDITS_FADE)
	tween.tween_property(_credits, ^"modulate:a", 1.0, CREDITS_FADE)
	if _stage != null:
		_tween_look(_rest_look, 0.6)

func _close() -> void:
	if not _screen.visible or _leaving:
		return
	if _stage != null:
		_leave_stage()
		return
	_screen.hide()
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false

func _start_stage() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_alive() or get_tree().paused:
		return false
	var kazuo: NPC = null
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc != null and npc.npc_id == KAZUO and npc.global_position.distance_to(player.global_position) < KAZUO_RANGE:
			kazuo = npc
	if kazuo == null:
		return false
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_save()
	_hide_layers()
	_playing = true
	_stage = STAGE.new()
	add_child(_stage)
	_stage.begin(player, kazuo)
	_stage.show_at(0.0)
	return true

func _run_stage(delta: float) -> void:
	_clock += delta
	_stage.show_at(_clock)
	_set_bars(smoothstep(0.0, BAR_SECONDS, _clock) * (1.0 - smoothstep(STAGE.TITLE_AT, STAGE.TITLE_AT + TITLE_SECONDS, _clock)))
	_run_skip(delta)
	if _playing and _clock >= STAGE.TITLE_AT:
		_playing = false
		_open_title()

func _run_skip(delta: float) -> void:
	var holding := OPENING.SKIP_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	_skip_armed = _skip_armed or not holding
	_held = _held + delta if holding and _skip_armed and _playing else 0.0
	_skip_left = _skip_left - delta if _playing else 0.0
	_skip.visible = _skip_left > 0.0
	_skip.text = "Hold %s or %s to skip" % [ControlsMenu.button_name(&"ui_accept", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]
	_fill.scale.x = clampf(_held / hold_seconds, 0.0, 1.0)
	if _held >= hold_seconds and not _skipping:
		_skipping = true
		await _fade_black(1.0)
		_clock = maxf(_clock, STAGE.TITLE_AT)
		_fade_black(0.0)

func _open_title() -> void:
	for property: StringName in LIVE_LOOK:
		_rest_look[property] = _blur.get_shader_parameter(property)
		_blur.set_shader_parameter(property, LIVE_LOOK[property])
	_show_title(TITLE_SECONDS)

func _tween_look(look: Dictionary, seconds: float) -> void:
	var tween := create_tween().set_parallel()
	for property: StringName in look:
		tween.tween_property(_blur, "shader_parameter/%s" % property, look[property], seconds)

func _leave_stage() -> void:
	_leaving = true
	await _fade_black(1.0)
	_screen.hide()
	_stage.finish()
	_stage.queue_free()
	_stage = null
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()
	_save()
	await _fade_black(0.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().paused = false
	_leaving = false

func _fade_black(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, ^"modulate:a", alpha, BLACK_SECONDS)
	await tween.finished

func _save() -> void:
	if Save.active_slot != 0:
		Save.save_game()

func _hide_layers() -> void:
	var layers: Array[Node] = get_parent().find_children("*", "CanvasLayer", true, false)
	layers.append(Dialogue)
	for node in layers:
		var layer := node as CanvasLayer
		if layer != self and layer.visible:
			layer.hide()
			_hidden.append(layer)

func _set_bars(amount: float) -> void:
	_top.offset_bottom = BAR_HEIGHT * amount
	_bottom.offset_top = -BAR_HEIGHT * amount
