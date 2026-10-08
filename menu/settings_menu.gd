class_name SettingsMenu
extends Control

signal closed

@onready var _rows: VBoxContainer = $Column/Rows

## Wire every slider and Back
func _ready() -> void:
	for bus in Settings.BUSES:
		_slider(bus).value_changed.connect(_on_volume_changed.bind(bus))
	$Column/Back.pressed.connect(close)

## Move every slider to its saved volume then show
func open() -> void:
	for bus in Settings.BUSES:
		var volume := Settings.get_volume(bus)
		_slider(bus).set_value_no_signal(volume)
		_show_percent(bus, volume)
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
