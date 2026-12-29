class_name ControlsMenu
extends Control

signal closed

const NONE := "-"
const PAD_BUTTONS := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}
const PAD_AXES := {
	JOY_AXIS_LEFT_X: "Left stick",
	JOY_AXIS_LEFT_Y: "Left stick",
	JOY_AXIS_RIGHT_X: "Right stick",
	JOY_AXIS_RIGHT_Y: "Right stick",
	JOY_AXIS_TRIGGER_LEFT: "LT",
	JOY_AXIS_TRIGGER_RIGHT: "RT",
}
const MOUSE_BUTTONS := {
	MOUSE_BUTTON_LEFT: "Left click",
	MOUSE_BUTTON_RIGHT: "Right click",
	MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
}
const COLUMNS := [
	[
		["Movement", [
			{"name": "Move", "actions": [&"forward", &"left", &"back", &"right"]},
			{"name": "Look", "keys": "Mouse", "pad": "Right stick"},
			{"name": "Run", "actions": [&"run"]},
			{"name": "Jump", "actions": [&"jump"]},
			{"name": "Dodge", "actions": [&"dodge"]},
		]],
		["Menus", [
			{"name": "Inventory", "actions": [&"inventory"]},
			{"name": "Map", "actions": [&"island_map"]},
			{"name": "Missions", "actions": [&"missions"]},
			{"name": "Pause", "actions": [&"pause"]},
		]],
	],
	[
		["Combat", [
			{"name": "Attack", "actions": [&"attack"]},
			{"name": "Block", "actions": [&"block"]},
			{"name": "Lock on", "actions": [&"lock_on"]},
		]],
		["Items", [
			{"name": "Interact", "actions": [&"interact"]},
			{"name": "Drop", "actions": [&"drop"]},
			{"name": "Hotbar slot", "actions": Hotbar.KEY_ACTIONS, "span": true},
			{"name": "Next slot", "actions": [&"hotbar_next"]},
			{"name": "Previous slot", "actions": [&"hotbar_prev"]},
			{"name": "Equip", "actions": [&"equip_toggle"]},
		]],
	],
]
const MENU_ACTIONS: Array[StringName] = [&"pause", &"inventory", &"missions", &"drop"]
const MENU_KEYS: Array[StringName] = [&"ui_accept", &"ui_up", &"ui_down", &"ui_left", &"ui_right", &"take_half", &"mission_scroll_up", &"mission_scroll_down"]
const KEY_FONT_SIZE := 15
const CELL_WIDTH := 124.0
const CELL_TALL := 25.0
const CELL_KEY_TALL := 21.0
const CELL_KEY_ENDS := 5.0
const CELL_KEY_LINE := 0.45
const CELL_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]

@onready var _speeds: VBoxContainer = $Column/Speeds
@onready var _lists: Array[VBoxContainer] = [$Column/List/Left, $Column/List/Right]
@onready var _note: Label = $Column/Note

var _cells: Array[Dictionary] = []
var _row_names: Dictionary = {}
var _styles: Dictionary = {}
var _capture: Dictionary = {}
var _tilted: Dictionary = {}

func _ready() -> void:
	for device: String in Settings.LOOK_DEVICES:
		_slider(device).value_changed.connect(_on_speed_changed.bind(device))
	$Column/Buttons/Reset.pressed.connect(_on_reset_pressed)
	$Column/Buttons/Back.pressed.connect(close)
	for state in CELL_STATES:
		var box: StyleBox = get_theme_stylebox(state, &"Button").duplicate()
		box.content_margin_left = 6
		box.content_margin_right = 6
		box.content_margin_top = 1
		box.content_margin_bottom = 1
		_styles[state] = box
	for i in COLUMNS.size():
		for group: Array in COLUMNS[i]:
			_add_group(_lists[i], group[0], group[1])
	Settings.bindings_changed.connect(_refresh)
	_refresh()

func open() -> void:
	for device: String in Settings.LOOK_DEVICES:
		var speed := Settings.get_look_speed(device)
		_slider(device).set_value_no_signal(speed)
		_show_percent(device, speed)
	_end_capture("")
	show()

func close() -> void:
	_end_capture("")
	hide()
	closed.emit()

static func key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if not Settings.is_pad(event):
			return event_name(event)
	return NONE

static func pad_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if Settings.is_pad(event):
			return event_name(event)
	return NONE

static func button_name(action: StringName, pad: bool) -> String:
	return pad_name(action) if pad else key_name(action)

static func event_name(event: InputEvent) -> String:
	if event is InputEventKey:
		return _key_text(event)
	if event is InputEventMouseButton:
		return MOUSE_BUTTONS.get(event.button_index, "Mouse %d" % event.button_index)
	if event is InputEventJoypadButton:
		return PAD_BUTTONS.get(event.button_index, "Button %d" % event.button_index)
	if event is InputEventJoypadMotion:
		return PAD_AXES.get(event.axis, "Axis %d" % event.axis)
	return NONE

static func pad_used(event: InputEvent, was_pad: bool) -> bool:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		return true
	if event is InputEventKey or event is InputEventMouseButton:
		return false
	return was_pad

static func _key_text(key: InputEventKey) -> String:
	if key.physical_keycode == KEY_NONE:
		return OS.get_keycode_string(key.keycode)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(key.physical_keycode)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode))

static func _name_list(actions: Array, name_of: Callable) -> PackedStringArray:
	var names := PackedStringArray()
	for action: StringName in actions:
		var text: String = name_of.call(action)
		if text != NONE and text not in names:
			names.append(text)
	return names

static func _names(actions: Array, name_of: Callable, span: bool) -> String:
	var names := _name_list(actions, name_of)
	if names.is_empty():
		return NONE
	if span and names.size() > 1 and _in_order(names):
		return "%s to %s" % [names[0], names[-1]]
	return " ".join(names)

static func _in_order(names: PackedStringArray) -> bool:
	for i in names.size():
		if names[i].length() != 1 or names[i].unicode_at(0) != names[0].unicode_at(0) + i:
			return false
	return true

func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not is_visible_in_tree() or event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		_end_capture("")
		Dialogue.sounds.back()
	elif _takes(event, _capture["pad"]):
		_take(event)

func _add_group(list: VBoxContainer, heading: String, rows: Array) -> void:
	if list.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 10
		list.add_child(gap)
	var title := Label.new()
	title.theme_type_variation = &"MenuSection"
	title.uppercase = true
	title.text = heading
	list.add_child(title)
	for row: Dictionary in rows:
		list.add_child(_row(row))

func _row(row: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = row["name"].to_pascal_case()
	line.add_theme_constant_override(&"separation", 8)
	line.add_child(_cell("Action", row["name"], &"MenuLabel", CELL_WIDTH))
	var actions: Array = row.get("actions", [])
	var keys: Control
	var pad: Control
	if actions.is_empty():
		keys = _set_cell("Keys", row["keys"])
		pad = _set_cell("Pad", row["pad"])
	else:
		for action: StringName in actions:
			_row_names[action] = row["name"]
		keys = _bind_cell("Keys", actions, false, row.get("span", false), CELL_WIDTH)
		pad = _bind_cell("Pad", actions, true, row.get("span", false), 0)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(keys)
	line.add_child(pad)
	return line

func _cell(cell_name: String, text: String, variation: StringName, width: float) -> Label:
	var label := Label.new()
	label.name = cell_name
	label.text = text
	label.theme_type_variation = variation
	label.custom_minimum_size.x = width
	return label

## Key that can't be changed
func _set_cell(cell_name: String, text: String) -> KeyWords:
	var words := _key_words(CELL_WIDTH)
	words.name = cell_name
	words.add_theme_stylebox_override(&"normal", _styles[&"normal"])
	words.show_words(text, [text])
	return words

func _key_words(narrowest: float) -> KeyWords:
	var words := KeyWords.new()
	words.stroked = false
	words.line_height = CELL_TALL
	words.key_tall = CELL_KEY_TALL
	words.key_line = CELL_KEY_LINE
	words.key_ends = CELL_KEY_ENDS
	words.narrowest = narrowest
	words.add_theme_font_size_override(&"font_size", KEY_FONT_SIZE)
	return words

func _bind_cell(cell_name: String, actions: Array, pad: bool, span: bool, width: float) -> Button:
	var button := Button.new()
	button.name = cell_name
	button.custom_minimum_size.x = width
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override(&"font_size", KEY_FONT_SIZE)
	button.add_theme_color_override(&"font_color", Color.TRANSPARENT)
	button.custom_minimum_size.y = CELL_TALL
	for state: StringName in _styles:
		button.add_theme_stylebox_override(state, _styles[state])
	button.pressed.connect(_start_capture.bind(button, actions, pad))
	var words := _key_words(0.0)
	words.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(words)
	button.draw.connect(func() -> void: words.visible = not button.has_focus() and not button.is_hovered())
	_cells.append({"cell": button, "words": words, "actions": actions, "pad": pad, "span": span})
	return button

func _refresh() -> void:
	for entry in _cells:
		var name_of := pad_name if entry["pad"] else key_name
		var text := _names(entry["actions"], name_of, entry["span"])
		entry["cell"].text = text
		var keys: Array[String] = []
		for key in _name_list(entry["actions"], name_of):
			if " to " not in text or key in text.split(" "):
				keys.append(key)
		entry["words"].show_words(text, keys)
	if not _capture.is_empty():
		_prompt()

func _start_capture(cell: Button, actions: Array, pad: bool) -> void:
	_capture = {"cell": cell, "actions": actions, "pad": pad, "step": 0}
	_note.text = "%s or %s to cancel" % [key_name(&"ui_cancel"), pad_name(&"ui_cancel")]
	_prompt()

func _prompt() -> void:
	var actions: Array = _capture["actions"]
	var what := "button" if _capture["pad"] else "key"
	var text := "Press a %s" % what
	if actions.size() > 1:
		text = "%s for %s" % [what.capitalize(), String(actions[_capture["step"]]).capitalize()]
	for entry in _cells:
		if entry["cell"] == _capture["cell"]:
			entry["cell"].text = text
			entry["words"].show_words(text)

func _end_capture(note: String) -> void:
	_capture = {}
	_note.text = note
	_refresh()

func _takes(event: InputEvent, pad: bool) -> bool:
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < 0.5:
			_tilted.erase(event.axis)
			return false
		if _tilted.has(event.axis):
			return false
		_tilted[event.axis] = true
		return pad
	if event is InputEventJoypadButton:
		return pad and event.pressed
	if event is InputEventKey:
		return not pad and event.pressed and not event.echo
	if event is InputEventMouseButton:
		return not pad and event.pressed
	return false

func _take(event: InputEvent) -> void:
	var action: StringName = _capture["actions"][_capture["step"]]
	var note := _assign(action, _capture["pad"], event)
	if note.begins_with("!"):
		_note.text = note.substr(1)
		return
	_capture["step"] += 1
	if _capture["step"] == _capture["actions"].size():
		_end_capture(note)
	else:
		_note.text = note
		_prompt()

func _assign(action: StringName, pad: bool, event: InputEvent) -> String:
	if not _allowed(action, event):
		return "!Menus need %s, pick another" % event_name(event)
	var old: InputEvent = null
	for bound in InputMap.action_get_events(action):
		if Settings.is_pad(bound) == pad:
			old = bound
	var note := ""
	for other: StringName in _row_names:
		if other == action or not InputMap.event_is_action(event, other, event is InputEventJoypadMotion):
			continue
		if old == null or not _allowed(other, old):
			return "!%s is taken by %s" % [event_name(event), _row_names[other]]
		note = "%s moved to %s" % [_row_names[other], event_name(old)]
		Settings.set_binding(other, pad, old)
		break
	Settings.set_binding(action, pad, event)
	return note

func _allowed(action: StringName, event: InputEvent) -> bool:
	if InputMap.event_is_action(event, &"ui_cancel"):
		return false
	if action not in MENU_ACTIONS:
		return true
	for menu_key in MENU_KEYS:
		if InputMap.event_is_action(event, menu_key):
			return false
	return true

func _slider(device: String) -> HSlider:
	return _speeds.get_node("%s/Slider" % device.capitalize()) as HSlider

func _show_percent(device: String, speed: float) -> void:
	(_speeds.get_node("%s/Value" % device.capitalize()) as Label).text = "%d%%" % roundi(speed * 100.0)

func _on_speed_changed(value: float, device: String) -> void:
	Settings.set_look_speed(device, value)
	_show_percent(device, value)

func _on_reset_pressed() -> void:
	_capture = {}
	Settings.reset_bindings()
	_note.text = "Controls reset to defaults"
