extends Control

## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]

@onready var _main: Control = $Main
@onready var _new_game: Button = $Main/Buttons/NewGame
@onready var _continue: Button = $Main/Buttons/Continue
@onready var _load_game: Button = $Main/Buttons/LoadGame
@onready var _picker: SlotPicker = $SlotPicker
@onready var _settings: SettingsMenu = $SettingsMenu

## Wire every button then show the title screen
func _ready() -> void:
	_new_game.pressed.connect(_on_new_game_pressed)
	_continue.pressed.connect(Save.start_last_slot)
	_load_game.pressed.connect(_on_load_game_pressed)
	$Main/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Main/Buttons/Quit.pressed.connect(get_tree().quit)
	_picker.closed.connect(_show_main)
	_settings.closed.connect(_show_main)
	_show_main()

## Mouse moved? Drop the highlight
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()

## Keyboard or controller pressed with nothing highlighted? Highlight first button
func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action in NAV_ACTIONS:
		if event.is_action_pressed(action):
			_focus_first_control()
			return

## Grey out Continue and Load Game if nothing to load then show title screen
func _show_main() -> void:
	_set_enabled(_continue, Save.last_slot() != 0)
	_set_enabled(_load_game, Save.has_any_slot())
	_main.show()

## Enable or disable a button
func _set_enabled(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

## Highlight the first live control on whichever panel is open
func _focus_first_control() -> void:
	var panel: Control = _main
	if _picker.visible:
		panel = _picker
	elif _settings.visible:
		panel = _settings
	var first := panel.find_next_valid_focus()
	if first != null and panel.is_ancestor_of(first): # Nothing focusable in the panel? Leave it
		first.grab_focus()

## Hide title screen then open picker for a new game
func _on_new_game_pressed() -> void:
	_main.hide()
	_picker.open(SlotPicker.Mode.NEW)

## Hide title screen then open picker to load a game
func _on_load_game_pressed() -> void:
	_main.hide()
	_picker.open(SlotPicker.Mode.LOAD)

## Hide title screen then show settings
func _on_settings_pressed() -> void:
	_main.hide()
	_settings.open()
