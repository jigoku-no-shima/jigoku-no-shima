## Show pause screen over the game. Every quit saves first
extends CanvasLayer

const TITLE_SCENE := "res://menu/start_menu.tscn"
const TURN_TIME := 0.8
const MIN_SAVING_TIME := 0.5
const SETTLE_TIME := 0.3
const BRIGHTEN_TIME := 0.25
const CROSS_FADE_TIME := 0.2
const SAVED_HOLD_TIME := 1.5
const FADE_TIME := 0.5
const DIAMOND_DIM := 0.7

@onready var _main: Control = $Screen/Main
@onready var _save: Button = $Screen/Main/Buttons/Save
@onready var _settings: SettingsMenu = $Screen/SettingsMenu
@onready var _status: Control = $Screen/Main/SaveStatus
@onready var _diamond: Control = $Screen/Main/SaveStatus/Row/Diamond
# Inside plain Control, since containers reset child rotation
@onready var _icon: TextureRect = $Screen/Main/SaveStatus/Row/Diamond/Icon
@onready var _saving_text: Label = $Screen/Main/SaveStatus/Row/Words/Saving
@onready var _result_text: Label = $Screen/Main/SaveStatus/Row/Words/Result

var _mouse_mode_before: Input.MouseMode
var _status_tween: Tween
## Bumped by every new status, so older saves leave it alone
var _status_run := 0
## Set from Save press until Saved fades. Presses meanwhile do nothing
var _busy := false
## Set when last save failed, so each open says so until a save works
var _failed := false

func _ready() -> void:
	$Screen/Main/Buttons/Resume.pressed.connect(close)
	_save.pressed.connect(_on_save_pressed)
	$Screen/Main/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Screen/Main/Buttons/QuitToTitle.pressed.connect(_on_quit_to_title_pressed)
	$Screen/Main/Buttons/QuitGame.pressed.connect(_on_quit_game_pressed)
	_settings.closed.connect(_main.show)
	set_process(false)
	visible = false

## Save game and open settings on window close. Closes even if save fails
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if _settings.visible:
		Settings.save()
	if Save.active_slot != 0:
		Save.save_game()

func _process(delta: float) -> void:
	_icon.rotation += TAU / TURN_TIME * delta

func _input(event: InputEvent) -> void:
	if not visible:
		# Bag or mission screen paused the tree? Leave Escape to them
		if event.is_action_pressed("pause") and not get_tree().paused:
			open()
			# Take key even if open refuses, or player's quit gets Escape
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var panel: Control = _main
	if _settings.visible:
		panel = _settings
	MenuFocus.on_unhandled_input(event, panel)

func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_clear_status()
	if _failed:
		_show_failed()
	MenuFocus.set_enabled(_save, Save.active_slot != 0)
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true

func close() -> void:
	if not visible:
		return
	if _settings.visible:
		_settings.close()
	get_viewport().gui_release_focus()
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false

func _back() -> void:
	if _settings.visible:
		_settings.close()
	else:
		close()

func _on_save_pressed() -> void:
	if _busy:
		return
	var run := _show_saving()
	_busy = true
	var started := Time.get_ticks_msec()
	await _frame_drawn()
	# Quit already saved and left? Saving now would put player at zero
	if not is_inside_tree():
		return
	var saved := _save_slot()
	# Reopen or failed quit took over status? Leave it
	if run != _status_run:
		return
	var left := MIN_SAVING_TIME - (Time.get_ticks_msec() - started) / 1000.0
	_status_tween = create_tween()
	_status_tween.tween_interval(maxf(left, 0.0))
	_status_tween.tween_callback(_show_saved if saved else _show_failed)

## Wait until frame showing status is drawn
func _frame_drawn() -> void:
	# Grab tree first, since Quit to Title can remove menu between frames
	var tree := get_tree()
	# Frame reads input then draws, so second wait comes after Saving is drawn
	await tree.process_frame
	await tree.process_frame

## Show Saving with diamond spinning. Returns its run number
func _show_saving() -> int:
	_clear_status()
	# Square looks same every quarter turn, so this never jumps
	_icon.rotation = fmod(_icon.rotation, PI / 2)
	_icon.self_modulate.a = DIAMOND_DIM
	_diamond.show()
	_saving_text.modulate.a = 1.0
	_result_text.text = "Saved"
	_status.modulate.a = 1.0
	set_process(true)
	return _status_run

## Ease diamond to rest as Saving turns to Saved, hold, fade, then clear
func _show_saved() -> void:
	set_process(false)
	_status_tween = create_tween().set_parallel()
	_status_tween.tween_property(_icon, "rotation", _rest_angle(), SETTLE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_status_tween.tween_property(_icon, "self_modulate:a", 1.0, BRIGHTEN_TIME)
	_status_tween.tween_property(_saving_text, "modulate:a", 0.0, CROSS_FADE_TIME)
	_status_tween.tween_property(_result_text, "modulate:a", 1.0, CROSS_FADE_TIME)
	# Hold counts from swap start, so settle and cross-fade run inside it
	_status_tween.tween_interval(SAVED_HOLD_TIME)
	_status_tween.chain().tween_property(_status, "modulate:a", 0.0, FADE_TIME)
	_status_tween.chain().tween_callback(_clear_status)

## Find next quarter turn at least 30 degrees on, so diamond never stops dead
func _rest_angle() -> float:
	return ceilf((_icon.rotation + PI / 6) / (PI / 2)) * (PI / 2)

## Show Save failed. No diamond, since it means done
func _show_failed() -> void:
	_clear_status()
	_diamond.hide()
	_result_text.text = "Save failed"
	_result_text.modulate.a = 1.0
	_status.modulate.a = 1.0

## Hide status and stop whatever it was showing
func _clear_status() -> void:
	_status_run += 1
	if _status_tween:
		_status_tween.kill()
	_busy = false
	set_process(false)
	_status.modulate.a = 0.0
	_saving_text.modulate.a = 0.0
	_result_text.modulate.a = 0.0

func _on_settings_pressed() -> void:
	_main.hide()
	_settings.open()

func _on_quit_to_title_pressed() -> void:
	if not _save_before_quit():
		return
	var tree := get_tree()
	var err := tree.change_scene_to_file(TITLE_SCENE)
	if err != OK:
		push_error("PauseMenu: cannot open %s (%s)" % [TITLE_SCENE, error_string(err)])
		return
	# Game scene already left the tree, so it never runs unpaused
	tree.paused = false
	# Hide prompt after removal, since bodies leaving can show it again
	Dialogue.hide_prompt()

func _on_quit_game_pressed() -> void:
	if _save_before_quit():
		get_tree().quit()

## Save active slot. True if saved or no slot open
func _save_before_quit() -> bool:
	if Save.active_slot == 0 or _save_slot():
		return true
	_show_failed()
	return false

## Save active slot and remember if it failed. True if saved
func _save_slot() -> bool:
	_failed = not Save.save_game()
	return not _failed
