class_name SlotPicker
extends Control

signal closed

## Which job the picker is doing. Same screen for both
enum Mode { NEW, LOAD }

const DATE_LIT := Color(0.067, 0.067, 0.078)
const DATE_OFF := Color(1, 1, 1, 0.3)
const DATE_IDLE := Color(1, 1, 1, 0.55)

var _mode := Mode.NEW
var _pending_slot := 0

@onready var _title: Label = $Column/Title
@onready var _rows: VBoxContainer = $Column/Rows
@onready var _back: Button = $Column/Back
@onready var _dim: ColorRect = $Dim
@onready var _confirm: ConfirmationDialog = $Confirm
@onready var _delete_confirm: ConfirmationDialog = $DeleteConfirm

## Wire the slot buttons, Delete buttons, Back, and both dialogs
func _ready() -> void:
	for slot in range(1, Save.SLOT_COUNT + 1):
		var button := _slot_button(slot)
		button.pressed.connect(_on_slot_pressed.bind(slot))
		# Run after hover and focus finish updating
		for changed in [button.focus_entered, button.focus_exited, button.mouse_entered, button.mouse_exited]:
			(changed as Signal).connect(_tint_date.bind(slot), CONNECT_DEFERRED)
		_delete_button(slot).pressed.connect(_on_delete_pressed.bind(slot))
	_back.pressed.connect(_on_back_pressed)
	for dialog in [_confirm, _delete_confirm]:
		dialog.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dialog.visibility_changed.connect(_update_dim)
	_confirm.confirmed.connect(_on_overwrite_confirmed)
	_delete_confirm.confirmed.connect(_on_delete_confirmed)

## Set the title, fill in each slot's date and Delete button, then show
func open(mode: Mode) -> void:
	_mode = mode
	_title.text = "New Game" if mode == Mode.NEW else "Load Game"
	for slot in range(1, Save.SLOT_COUNT + 1):
		var saved_at := Save.slot_saved_at(slot)
		var occupied := Save.slot_exists(slot)
		var button := _slot_button(slot)
		_date_label(slot).text = "Damaged" if occupied and saved_at == 0 else _saved_at_text(saved_at)
		MenuFocus.set_enabled(button, mode == Mode.NEW or occupied) # Load mode cannot open an empty slot
		_tint_date(slot)
		var delete := _delete_button(slot)
		delete.visible = mode == Mode.LOAD
		MenuFocus.set_enabled(delete, occupied) # Nothing to delete?
		# Hide but keep its space, so rows stay aligned
		delete.modulate.a = 1.0 if occupied else 0.0
	show()

## Get the button node for a slot number
func _slot_button(slot: int) -> Button:
	return _rows.get_node("Row%d/Slot%d" % [slot, slot]) as Button

func _date_label(slot: int) -> Label:
	return _slot_button(slot).get_node("Date") as Label

## Get the Delete button node for a slot number
func _delete_button(slot: int) -> Button:
	return _rows.get_node("Row%d/Delete%d" % [slot, slot]) as Button

## Turn a save timestamp into readable local time. Empty if 0
func _saved_at_text(saved_at: int) -> String:
	if saved_at == 0:
		return "Empty"
	var local := saved_at + int(Time.get_time_zone_from_system()["bias"]) * 60 # Unix time is UTC. Shift to local
	return Time.get_datetime_string_from_unix_time(local, true).left(16)

func _tint_date(slot: int) -> void:
	var button := _slot_button(slot)
	var color := DATE_IDLE
	if button.disabled:
		color = DATE_OFF
	elif button.has_focus() or button.is_hovered():
		color = DATE_LIT
	_date_label(slot).add_theme_color_override(&"font_color", color)

func _update_dim() -> void:
	_dim.visible = _confirm.visible or _delete_confirm.visible

## Show dialog with Cancel highlighted, so stray press never confirms
func _ask(dialog: ConfirmationDialog, text: String) -> void:
	dialog.dialog_text = text
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

## Load the slot, start a new game on it, or ask before overwriting
func _on_slot_pressed(slot: int) -> void:
	if _mode == Mode.LOAD:
		Save.start_slot(slot)
		return
	if not Save.slot_exists(slot): # Empty slot needs no confirm
		Save.start_new_game(slot)
		return
	_pending_slot = slot
	_ask(_confirm, "Slot %d already has a save. Overwrite it?" % slot)

## Player said Overwrite. Start a new game on the slot they clicked
func _on_overwrite_confirmed() -> void:
	Save.start_new_game(_pending_slot)

## Ask before deleting the slot they clicked
func _on_delete_pressed(slot: int) -> void:
	_pending_slot = slot
	_ask(_delete_confirm, "Delete slot %d? This cannot be undone." % slot)

## Player said Delete. Remove slot save and backup then redraw the rows
func _on_delete_confirmed() -> void:
	Save.delete_slot(_pending_slot)
	open(_mode)

func back() -> bool:
	if _confirm.visible or _delete_confirm.visible:
		return false
	_on_back_pressed()
	return true

## Hide picker then tell the start menu it closed
func _on_back_pressed() -> void:
	hide()
	closed.emit()
