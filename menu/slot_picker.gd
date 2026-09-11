class_name SlotPicker
extends Control

signal closed

enum Mode { NEW, LOAD }

var _mode := Mode.NEW
var _pending_slot := 0

@onready var _title: Label = $Title
@onready var _rows: VBoxContainer = $Rows
@onready var _back: Button = $Rows/Back
@onready var _confirm: ConfirmationDialog = $Confirm
@onready var _delete_confirm: ConfirmationDialog = $DeleteConfirm

## Wire every button and both confirm dialogs
func _ready() -> void:
	for slot in range(1, Save.SLOT_COUNT + 1):
		_slot_button(slot).pressed.connect(_on_slot_pressed.bind(slot))
		_delete_button(slot).pressed.connect(_on_delete_pressed.bind(slot))
	_back.pressed.connect(_on_back_pressed)
	_confirm.confirmed.connect(_on_overwrite_confirmed)
	_delete_confirm.confirmed.connect(_on_delete_confirmed)

## Show the picker in New or Load mode then refresh every row
func open(mode: Mode) -> void:
	_mode = mode
	_title.text = "New Game" if mode == Mode.NEW else "Load Game"
	for slot in range(1, Save.SLOT_COUNT + 1):
		var saved_at := Save.slot_saved_at(slot)
		var occupied := saved_at != 0
		var button := _slot_button(slot)
		button.text = "Slot %d    %s" % [slot, _saved_at_text(saved_at)]
		_set_enabled(button, mode == Mode.NEW or occupied) # Load mode cannot open an empty slot
		var delete := _delete_button(slot)
		delete.visible = mode == Mode.LOAD
		_set_enabled(delete, occupied) # Nothing to delete?
	show()

## Slot button of a row
func _slot_button(slot: int) -> Button:
	return _rows.get_node("Row%d/Slot%d" % [slot, slot]) as Button

## Delete button of a row
func _delete_button(slot: int) -> Button:
	return _rows.get_node("Row%d/Delete%d" % [slot, slot]) as Button

## Enable or disable a button
func _set_enabled(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

## Local date and time of a save. "Empty" if none
func _saved_at_text(saved_at: int) -> String:
	if saved_at == 0:
		return "Empty"
	var local := saved_at + int(Time.get_time_zone_from_system()["bias"]) * 60 # Unix time is UTC. Shift to local
	return Time.get_datetime_string_from_unix_time(local, true)

## Load the slot, or start a new game in it. Ask first if that would overwrite a save
func _on_slot_pressed(slot: int) -> void:
	if _mode == Mode.LOAD:
		Save.start_slot(slot)
		return
	if not Save.slot_exists(slot): # Empty slot needs no confirm
		Save.start_new_game(slot)
		return
	_pending_slot = slot
	_confirm.dialog_text = "Slot %d already has a save. Overwrite it?" % slot
	_confirm.popup_centered()

## Overwrite confirmed. Start a new game in the pending slot
func _on_overwrite_confirmed() -> void:
	Save.start_new_game(_pending_slot)

## Ask before deleting
func _on_delete_pressed(slot: int) -> void:
	_pending_slot = slot
	_delete_confirm.dialog_text = "Delete slot %d? This cannot be undone." % slot
	_delete_confirm.popup_centered()

## Delete confirmed. Remove the file then refresh the rows
func _on_delete_confirmed() -> void:
	Save.delete_slot(_pending_slot)
	open(_mode)

## Hide the picker and tell the menu
func _on_back_pressed() -> void:
	hide()
	closed.emit()
