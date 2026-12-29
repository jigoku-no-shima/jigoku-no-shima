extends Control

@onready var _main: Control = $Main
@onready var _new_game: Button = $Main/Column/Buttons/NewGame
@onready var _continue: Button = $Main/Column/Buttons/Continue
@onready var _load_game: Button = $Main/Column/Buttons/LoadGame
@onready var _picker: SlotPicker = $SlotPicker
@onready var _settings: SettingsMenu = $SettingsMenu
@onready var _credits: Credits = $Credits

var _error := AcceptDialog.new()
var _error_dim := ColorRect.new()

## Wire every button then show the title screen
func _ready() -> void:
	_new_game.pressed.connect(_on_new_game_pressed)
	_continue.pressed.connect(Save.start_last_slot)
	_load_game.pressed.connect(_on_load_game_pressed)
	$Main/Column/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Main/Column/Buttons/Credits.pressed.connect(_on_credits_pressed)
	$Main/Column/Buttons/Quit.pressed.connect(get_tree().quit)
	_picker.closed.connect(_show_main)
	_settings.closed.connect(_show_main)
	_credits.closed.connect(_show_main)
	_add_error_dialog()
	$Main/Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	Save.open_failed.connect(_on_open_failed)
	_show_main()

## Build the dialog that says why the game would not open, styled like the slot picker's
func _add_error_dialog() -> void:
	_error_dim.color = Color(0, 0, 0, 0.5)
	_error_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_error_dim.hide()
	add_child(_error_dim)
	_error.title = "Cannot Start"
	_error.borderless = true
	_error.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.visibility_changed.connect(func() -> void: _error_dim.visible = _error.visible)
	add_child(_error)

## The game could not open. Say why, instead of leaving the menu sitting there
func _on_open_failed(message: String) -> void:
	_error.dialog_text = message
	_error.popup_centered()
	_error.get_ok_button().grab_focus()

## Escape or B steps back a page. Mouse moved? Drop the highlight
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _back():
		get_viewport().set_input_as_handled()
		return
	MenuFocus.on_input(event, get_viewport())

## Highlight open panel's first control on first key or button press
func _unhandled_input(event: InputEvent) -> void:
	var panel: Control = _main
	if _picker.visible:
		panel = _picker
	elif _settings.visible:
		panel = _settings
	MenuFocus.on_unhandled_input(event, panel)

func _back() -> bool:
	if _picker.visible:
		return _picker.back()
	if _settings.visible:
		_settings.back()
		return true
	return false

## Grey out Continue and Load Game if nothing to load then show title screen
func _show_main() -> void:
	MenuFocus.set_enabled(_continue, Save.last_slot() != 0)
	MenuFocus.set_enabled(_load_game, Save.has_any_slot())
	_main.show()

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

func _on_credits_pressed() -> void:
	_main.hide()
	_credits.open()
