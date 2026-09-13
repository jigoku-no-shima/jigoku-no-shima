class_name SettingsMenu
extends Control

signal closed

@onready var _rows: VBoxContainer = $Rows

## Wire every slider and Back
func _ready() -> void:
	for bus in Settings.BUSES:
		_slider(bus).value_changed.connect(_on_volume_changed.bind(bus))
	$Rows/Back.pressed.connect(_on_back_pressed)

## Move every slider to its saved volume then show
func open() -> void:
	for bus in Settings.BUSES:
		_slider(bus).set_value_no_signal(Settings.get_volume(bus))
	show()

## Slider of a bus row
func _slider(bus: String) -> HSlider:
	return _rows.get_node("%s/Slider" % bus) as HSlider

## Apply while the slider moves. Saved on Back
func _on_volume_changed(value: float, bus: String) -> void:
	Settings.set_volume(bus, value)

## Write the file, hide, then tell the start menu it closed
func _on_back_pressed() -> void:
	Settings.save()
	hide()
	closed.emit()
