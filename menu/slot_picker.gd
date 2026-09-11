class_name SlotPicker
extends Control

signal closed

## Which job the picker is doing. Same screen for both
enum Mode { NEW, LOAD }

var _mode := Mode.NEW

var _pending_slot := 0

@onready var _title: Label = $Title
@onready var _rows: VBoxContainer = $Rows
@onready var _back: Button = $Rows/Back
@onready var _confirm: ConfirmationDialog = $Confirm

## Wire the slot buttons, Back, and the overwrite dialog
func _ready() -> void:
	for slot in range(1, Save.SLOT_COUNT + 1):
		_slot_button(slot).pressed.connect(_on_slot_pressed.bind(slot))
	_back.pressed.connect(_on_back_pressed)
	_confirm.confirmed.connect(_on_overwrite_confirmed)

## Set the title, fill in each slot's date, then show
func open(mode: Mode) -> void:
	_mode = mode
	_title.text = "New Game" if mode == Mode.NEW else "Load Game"
	for slot in range(1, Save.SLOT_COUNT + 1):
		var button := _slot_button(slot)
		var saved_at := Save.slot_saved_at(slot)
		button.text = "Slot %d    %s" % [slot, _saved_at_text(saved_at)]
		button.disabled = mode == Mode.LOAD and saved_at == 0
	show()

## Get the button node for a slot number
func _slot_button(slot: int) -> Button:
	return _rows.get_node("Slot%d" % slot) as Button

## Turn a save timestamp into readable local time. Empty if 0
func _saved_at_text(saved_at: int) -> String:
	if saved_at == 0:
		return "Empty"
	var local := saved_at + int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_datetime_string_from_unix_time(local, true)

## Load the slot, start a new game on it, or ask before overwriting
func _on_slot_pressed(slot: int) -> void:
	if _mode == Mode.LOAD:
		Save.start_slot(slot)
		return
	if not Save.slot_exists(slot):
		Save.start_new_game(slot)
		return
	_pending_slot = slot
	_confirm.dialog_text = "Slot %d already has a save. Overwrite it?" % slot
	_confirm.popup_centered()

## Player said Overwrite. Start a new game on the slot they clicked
func _on_overwrite_confirmed() -> void:
	Save.start_new_game(_pending_slot)

## Hide picker then tell the start menu it closed
func _on_back_pressed() -> void:
	hide()
	closed.emit()
