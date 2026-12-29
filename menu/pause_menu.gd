## Show pause screen over the game. Every quit saves first
extends CanvasLayer

const TITLE_SCENE := "res://intro/intro.tscn"

@onready var _main: Control = $Screen/Main
@onready var _save: Button = $Screen/Main/Buttons/Save
@onready var _settings: SettingsMenu = $Screen/SettingsMenu
@onready var _status: SaveStatus = $Screen/Main/SaveStatus/Status

var _mouse_mode_before: Input.MouseMode
# Skip focus pause in editor runs, so clicking into editor never pauses game
var _debugger := EngineDebugger.is_active()
# Last frame where click only brings window back. -1 if none
var _ignore_clicks_until := -1
var _open_tween: Tween

func _ready() -> void:
	$Screen/Main/Buttons/Resume.pressed.connect(close)
	_save.pressed.connect(_on_save_pressed)
	$Screen/Main/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Screen/Main/Buttons/QuitToTitle.pressed.connect(_on_quit_to_title_pressed)
	$Screen/Main/Buttons/QuitGame.pressed.connect(_on_quit_game_pressed)
	_settings.closed.connect(_main.show)
	Save.saved.connect(_on_saved)
	$Screen/Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	visible = false
	# Lost focus during load? Menu missed that message, so pause now
	if not get_window().has_focus():
		_on_focus_lost()

## Save game on window close, pause on focus loss. Closes even if save fails
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			if Save.active_slot != 0:
				Save.save_game()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_on_focus_lost()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			# Click that brought window back lands this frame or next
			_ignore_clicks_until = Engine.get_process_frames() + 1

func _input(event: InputEvent) -> void:
	if not visible:
		# Bag or mission screen paused the tree? Leave Escape to them
		if event.is_action_pressed("pause") and not get_tree().paused:
			open()
			# Take key even if open refuses
			get_viewport().set_input_as_handled()
		return
	# Click that brought window back? Never press button with it
	if event is InputEventMouseButton and event.is_pressed() and Engine.get_process_frames() <= _ignore_clicks_until:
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
	_status.clear()
	if Save.last_save_failed:
		_status.show_failed()
	MenuFocus.set_enabled(_save, Save.active_slot != 0)
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true
	_open_tween = MenuFocus.play_open(_open_tween, $Screen, _main)

func close() -> void:
	if not visible:
		return
	if _settings.visible:
		_settings.close()
	get_viewport().gui_release_focus()
	visible = false
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false

## Pause once focus message is handled
func _on_focus_lost() -> void:
	if not _debugger:
		open.call_deferred()

func _back() -> void:
	if _settings.visible:
		_settings.back()
	else:
		close()

func _on_save_pressed() -> void:
	# Saving or Saved still showing? Presses meanwhile do nothing
	if _status.is_busy():
		return
	var run := _status.show_saving()
	await _status.wait_drawn()
	# Quit already saved and left? Saving now would put player at zero
	if not is_inside_tree():
		return
	_status.show_result(run, Save.save_game())

## Show failure of save made while open, like autosave already running
func _on_saved(ok: bool) -> void:
	if visible and not ok and not _status.is_busy():
		_status.show_failed()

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
	if Save.active_slot == 0 or Save.save_game():
		return true
	_status.show_failed()
	return false
