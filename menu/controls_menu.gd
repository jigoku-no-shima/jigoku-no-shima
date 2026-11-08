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
		]],
		["Combat", [
			{"name": "Attack", "actions": [&"attack"]},
			{"name": "Block", "actions": [&"block"]},
			{"name": "Lock on", "actions": [&"lock_on"]},
		]],
	],
	[
		["Items", [
			{"name": "Interact", "actions": [&"interact"]},
			{"name": "Drop", "actions": [&"drop"]},
			{"name": "Hotbar slot", "actions": Hotbar.KEY_ACTIONS, "span": true},
			{"name": "Next slot", "actions": [&"hotbar_next"]},
			{"name": "Previous slot", "actions": [&"hotbar_prev"]},
			{"name": "Equip", "actions": [&"equip_toggle"]},
		]],
		["Menus", [
			{"name": "Bag", "actions": [&"inventory"]},
			{"name": "Missions", "actions": [&"missions"]},
			{"name": "Pause", "actions": [&"pause"]},
		]],
	],
]

@onready var _speeds: VBoxContainer = $Column/Speeds
@onready var _lists: Array[VBoxContainer] = [$Column/List/Left, $Column/List/Right]

func _ready() -> void:
	for device: String in Settings.LOOK_DEVICES:
		_slider(device).value_changed.connect(_on_speed_changed.bind(device))
	$Column/Back.pressed.connect(close)
	for i in COLUMNS.size():
		for group: Array in COLUMNS[i]:
			_add_group(_lists[i], group[0], group[1])

func open() -> void:
	for device: String in Settings.LOOK_DEVICES:
		var speed := Settings.get_look_speed(device)
		_slider(device).set_value_no_signal(speed)
		_show_percent(device, speed)
	show()

func close() -> void:
	hide()
	closed.emit()

static func key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return _key_text(event)
		if event is InputEventMouseButton:
			return MOUSE_BUTTONS.get(event.button_index, "Mouse %d" % event.button_index)
	return NONE

static func pad_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			return PAD_BUTTONS.get(event.button_index, "Button %d" % event.button_index)
		if event is InputEventJoypadMotion:
			return PAD_AXES.get(event.axis, "Axis %d" % event.axis)
	return NONE

static func _key_text(key: InputEventKey) -> String:
	if key.physical_keycode == KEY_NONE:
		return OS.get_keycode_string(key.keycode)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(key.physical_keycode)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode))

static func _names(actions: Array, name_of: Callable, span: bool) -> String:
	var names := PackedStringArray()
	for action: StringName in actions:
		var text: String = name_of.call(action)
		if text != NONE and text not in names:
			names.append(text)
	if names.is_empty():
		return NONE
	if span and names.size() > 1:
		return "%s to %s" % [names[0], names[-1]]
	return " ".join(names)

func _add_group(list: VBoxContainer, heading: String, rows: Array) -> void:
	if list.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 10
		list.add_child(gap)
	var title := Label.new()
	title.theme_type_variation = &"MenuNote"
	title.uppercase = true
	title.text = heading
	list.add_child(title)
	for row: Dictionary in rows:
		var actions: Array = row.get("actions", [])
		var span: bool = row.get("span", false)
		list.add_child(_row(
			row["name"],
			row.get("keys", _names(actions, key_name, span)),
			row.get("pad", _names(actions, pad_name, span))))

func _row(action: String, keys: String, pad: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = action.to_pascal_case()
	row.add_theme_constant_override(&"separation", 8)
	row.add_child(_cell("Action", action, &"MenuLabel", 124))
	row.add_child(_cell("Keys", keys, &"", 124))
	var last := _cell("Pad", pad, &"", 0)
	last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(last)
	return row

func _cell(cell_name: String, text: String, variation: StringName, width: float) -> Label:
	var label := Label.new()
	label.name = cell_name
	label.text = text
	label.theme_type_variation = variation
	label.custom_minimum_size.x = width
	return label

func _slider(device: String) -> HSlider:
	return _speeds.get_node("%s/Slider" % device.capitalize()) as HSlider

func _show_percent(device: String, speed: float) -> void:
	(_speeds.get_node("%s/Value" % device.capitalize()) as Label).text = "%d%%" % roundi(speed * 100.0)

func _on_speed_changed(value: float, device: String) -> void:
	Settings.set_look_speed(device, value)
	_show_percent(device, value)
