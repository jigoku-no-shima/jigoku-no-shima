extends Node

const PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX"]

var _config := ConfigFile.new()

## Read the file then apply every volume. No file means full volume everywhere
func _ready() -> void:
	var err := _config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_error("Settings: cannot read %s (%s)" % [PATH, error_string(err)])
	for bus in BUSES:
		_apply(bus, get_volume(bus))

## Volume of a bus: 0 to 1. 1 if never set
func get_volume(bus: String) -> float:
	return clampf(float(_config.get_value("audio", bus.to_lower(), 1.0)), 0.0, 1.0)

## Set a bus volume 0 to 1 and apply it now. save() keeps it
func set_volume(bus: String, linear: float) -> void:
	linear = clampf(linear, 0.0, 1.0)
	_config.set_value("audio", bus.to_lower(), linear)
	_apply(bus, linear)

## Write the file. Errors if it cannot
func save() -> void:
	var err := _config.save(PATH)
	if err != OK:
		push_error("Settings: cannot write %s (%s)" % [PATH, error_string(err)])

## Move the bus fader. At 0 mute the bus instead since faders have no true zero dB
func _apply(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		push_error("Settings: no audio bus named '%s'" % bus)
		return
	AudioServer.set_bus_mute(idx, linear <= 0.0)
	if linear > 0.0:
		AudioServer.set_bus_volume_linear(idx, linear)
