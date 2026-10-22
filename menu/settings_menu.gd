class_name SettingsMenu
extends Control

signal closed

@onready var _rows: VBoxContainer = $Column/Rows
@onready var _display: OptionPicker = $Column/Rows/Display/Picker

## Wire every slider, display picker, and Back
func _ready() -> void:
	for bus in Settings.BUSES:
		_slider(bus).value_changed.connect(_on_volume_changed.bind(bus))
	var names := PackedStringArray()
	for mode: String in Settings.DISPLAY_MODES:
		names.append(mode.capitalize())
	_display.options = names
	_display.changed.connect(_on_display_changed)
	$Column/Back.pressed.connect(close)

## Move every slider and display picker to saved settings then show
func open() -> void:
	for bus in Settings.BUSES:
		var volume := Settings.get_volume(bus)
		_slider(bus).set_value_no_signal(volume)
		_show_percent(bus, volume)
	_display.select(Settings.DISPLAY_MODES.find(Settings.get_display_mode()))
	show()

## Write settings file, hide, then emit closed
func close() -> void:
	Settings.save()
	hide()
	closed.emit()

## Slider of a bus row
func _slider(bus: String) -> HSlider:
	return _rows.get_node("%s/Slider" % bus) as HSlider

func _show_percent(bus: String, volume: float) -> void:
	(_rows.get_node("%s/Value" % bus) as Label).text = "%d%%" % roundi(volume * 100.0)

## Apply while slider moves. Saved on close
func _on_volume_changed(value: float, bus: String) -> void:
	Settings.set_volume(bus, value)
	_show_percent(bus, value)

## Apply picked mode now. Saved on close
func _on_display_changed(index: int) -> void:
	Settings.set_display_mode(Settings.DISPLAY_MODES[index])
