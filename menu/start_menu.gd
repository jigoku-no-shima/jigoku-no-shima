extends Control

const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]

@onready var _main: Control = $Main
@onready var _new_game: Button = $Main/Buttons/NewGame
@onready var _continue: Button = $Main/Buttons/Continue
@onready var _load_game: Button = $Main/Buttons/LoadGame
@onready var _picker: SlotPicker = $SlotPicker
@onready var _settings: SettingsMenu = $SettingsMenu

func _ready() -> void:
	_new_game.pressed.connect(_on_new_game_pressed)
	_continue.pressed.connect(Save.start_last_slot)
	_load_game.pressed.connect(_on_load_game_pressed)
	$Main/Buttons/Settings.pressed.connect(_on_settings_pressed)
	$Main/Buttons/Quit.pressed.connect(get_tree().quit)
	_picker.closed.connect(_show_main)
	_settings.closed.connect(_show_main)
	_show_main()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action in NAV_ACTIONS:
		if event.is_action_pressed(action):
			_focus_first_button()
			return

func _show_main() -> void:
	_continue.disabled = Save.last_slot() == 0
	_load_game.disabled = not Save.has_any_slot()
	_main.show()

func _focus_first_button() -> void:
	var panel: Control = _main
	if _picker.visible:
		panel = _picker
	elif _settings.visible:
		panel = _settings
	for button in panel.find_children("*", "Button", true, false):
		if not button.disabled:
			button.grab_focus()
			return

func _on_new_game_pressed() -> void:
	_main.hide()
	_picker.open(SlotPicker.Mode.NEW)

func _on_load_game_pressed() -> void:
	_main.hide()
	_picker.open(SlotPicker.Mode.LOAD)

func _on_settings_pressed() -> void:
	_main.hide()
	_settings.show()
