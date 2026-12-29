extends CanvasLayer

const TRUTH := &"the_truth"
const GROUP := &"ending"
const SHORE := &"lantern_shore"
const STAGE := preload("res://ui/ending/ending_stage.gd")
const LANTERNS := preload("res://ui/ending/lantern_stage.gd")
const OPENING := preload("res://ui/opening/opening.gd")
const KAZUO := &"kazuo"
const KAZUO_RANGE := 12.0
const BAR_HEIGHT := 64.0
const BAR_SECONDS := 0.6
const SKIP_SHOWN := 2.5
const BLACK_SECONDS := 0.4
const OPEN_SECONDS := 1.6
const TITLE_SECONDS := 2.2
const TITLE_HOLD := 3.0
const CREDITS_FADE := 0.6
const LIVE_LOOK := {&"blur": -4.0, &"brightness": 0.9, &"saturation": 1.0}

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
var _stage: Node3D
var _ends_at := 0.0
var _final := false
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
var _opening: Tween

func _ready() -> void:
	add_to_group(GROUP)
	_screen.hide()
	_set_bars(0.0)
	_credits.closed.connect(_close)
	Missions.changed.connect(_check)
	_arm.call_deferred()

func _arm() -> void:
	_armed = not Missions.is_done(TRUTH)

func _check() -> void:
	if _armed and Missions.is_done(TRUTH):
		_armed = false
		_start_halo()

func _process(delta: float) -> void:
	if _stage != null:
		_run_stage(minf(delta, 0.1))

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
	_tween_look(_rest_look, 0.6)

func _close() -> void:
	if not _screen.visible or _leaving:
		return
	_leave_stage()

func _start_halo() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_alive() or get_tree().paused:
		return
	var kazuo: NPC = null
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc != null and npc.npc_id == KAZUO and npc.global_position.distance_to(player.global_position) < KAZUO_RANGE:
			kazuo = npc
	if kazuo == null:
		return
	_take_over()
	_final = false
	_ends_at = STAGE.CRANE_AT
	_stage = STAGE.new()
	add_child(_stage)
	_stage.begin(player, kazuo)
	_run_from_start()

func start_lanterns(player: Player) -> void:
	if _playing or _leaving or get_tree().paused or not player.is_alive():
		return
	if player.is_holding():
		player.drop_held_item()
	player.lock_on.release()
	_take_over()
	_leaving = true
	await _fade_black(1.0)
	_leaving = false
	_final = true
	_ends_at = LANTERNS.ENDS_AT
	_stage = LANTERNS.new()
	add_child(_stage)
	_stage.begin(player)
	_run_from_start()
	_opening = create_tween()
	_opening.tween_property(_black, ^"modulate:a", 0.0, OPEN_SECONDS)

func _take_over() -> void:
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_save()
	_hide_layers()

func _run_from_start() -> void:
	_clock = 0.0
	_skipping = false
	_skip_armed = false
	_playing = true
	_stage.show_at(0.0)

func _run_stage(delta: float) -> void:
	_clock += delta
	_stage.show_at(_clock)
	_set_bars(smoothstep(0.0, BAR_SECONDS, _clock) * (1.0 - smoothstep(_ends_at, _ends_at + (TITLE_SECONDS if _final else BLACK_SECONDS), _clock)))
	_run_skip(delta)
	if _playing and _clock >= _ends_at:
		_playing = false
		if _final:
			Missions.talked_to(SHORE)
			_save()
			_open_title()
		else:
			_leave_stage()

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
		if _opening != null:
			_opening.kill()
		await _fade_black(1.0)
		_clock = maxf(_clock, _ends_at)
		if _final:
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
	_set_bars(0.0)
	_show_layers()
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

func _show_layers() -> void:
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()

func _exit_tree() -> void:
	_show_layers()

func _set_bars(amount: float) -> void:
	_top.offset_bottom = BAR_HEIGHT * amount
	_bottom.offset_top = -BAR_HEIGHT * amount
