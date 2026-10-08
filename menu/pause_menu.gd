## Show pause screen over the game. Every quit saves first
extends CanvasLayer

const TITLE_SCENE := "res://menu/start_menu.tscn"

@onready var _main: Control = $Screen/Main
@onready var _save: Button = $Screen/Main/Buttons/Save
@onready var _saved: Label = $Screen/Saved
@onready var _settings: SettingsMenu = $Screen/SettingsMenu

var _mouse_mode_before: Input.MouseMode

func _ready() -> void:
	$Screen/Main/Buttons/Resume.pressed.connect(close)
	_save.pressed.connect(_on_save_pressed)
	$Screen/Main/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Screen/Main/Buttons/QuitToTitle.pressed.connect(_on_quit_to_title_pressed)
	$Screen/Main/Buttons/QuitGame.pressed.connect(_on_quit_game_pressed)
	_settings.closed.connect(_main.show)
	visible = false

## Save game and open settings on window close. Closes even if save fails
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if _settings.visible:
		Settings.save()
	if Save.active_slot != 0:
		Save.save_game()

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
	_show_saved()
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
	if Save.save_game():
		_show_saved()
	else:
		_show_failed()

func _show_saved() -> void:
	var slot := Save.active_slot
	_saved.visible = slot != 0
	if slot != 0:
		_saved.text = "Saved " + ago(int(Time.get_unix_time_from_system()) - Save.slot_saved_at(slot))

func _show_failed() -> void:
	_saved.text = "Save failed"
	_saved.visible = true

## Describe a save's age, from just now to days
static func ago(seconds: int) -> String:
	if seconds < 60:
		return "just now"
	if seconds < 3600:
		return "%d min ago" % floori(seconds / 60.0)
	if seconds < 86400:
		return "%d h ago" % floori(seconds / 3600.0)
	var days := floori(seconds / 86400.0)
	return "%d day ago" % days if days == 1 else "%d days ago" % days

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
	_show_failed()
	return false
