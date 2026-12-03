extends Node

const PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX"]
## Mode names in picker order. Saved as words to keep file readable
const DISPLAY_MODES := ["windowed", "fullscreen"]
# Borderless fullscreen on purpose: exclusive needs windowed hop that flashes
const _WINDOW_MODES := {
	"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
	"fullscreen": DisplayServer.WINDOW_MODE_FULLSCREEN,
}
const RENDER_SCALES := [1.0, 0.75, 0.5]
const LOOK_DEVICES := ["mouse", "stick"]
const LOOK_MIN := 0.1
const LOOK_MAX := 2.0

var _config := ConfigFile.new()
# Changed since last write? Window close saves only then
var _changed := false

## Read file then apply volumes and display. No file means full volume, windowed
func _ready() -> void:
	_load()
	for bus in BUSES:
		_apply(bus, get_volume(bus))
	_limit_window()
	_apply_display(get_display_mode())
	_apply_render_scale(get_render_scale())

## Write unsaved changes on window close, since Godot quits right after
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _changed:
		save()

## Volume of a bus: 0 to 1. 1 if never set
func get_volume(bus: String) -> float:
	return clampf(float(_config.get_value("audio", bus.to_lower(), 1.0)), 0.0, 1.0)

## Set a bus volume 0 to 1 and apply it now. save() keeps it
func set_volume(bus: String, linear: float) -> void:
	linear = clampf(linear, 0.0, 1.0)
	_config.set_value("audio", bus.to_lower(), linear)
	_changed = true
	_apply(bus, linear)

## Display mode word from DISPLAY_MODES. Windowed if never set
func get_display_mode() -> String:
	return str(_config.get_value("display", "mode", "windowed"))

## Set display mode word and apply it now. save() keeps it
func set_display_mode(mode: String) -> void:
	if mode not in DISPLAY_MODES:
		push_error("Settings: unknown display mode '%s'" % mode)
		return
	_config.set_value("display", "mode", mode)
	_changed = true
	_apply_display(mode)

func get_render_scale() -> float:
	return float(_config.get_value("display", "render_scale", 1.0))

func set_render_scale(scale: float) -> void:
	if scale not in RENDER_SCALES:
		push_error("Settings: unknown render scale %s" % scale)
		return
	_config.set_value("display", "render_scale", scale)
	_changed = true
	_apply_render_scale(scale)

func get_look_speed(device: String) -> float:
	return clampf(float(_config.get_value("controls", device, 1.0)), LOOK_MIN, LOOK_MAX)

func set_look_speed(device: String, speed: float) -> void:
	if device not in LOOK_DEVICES:
		push_error("Settings: unknown look device '%s'" % device)
		return
	_config.set_value("controls", device, clampf(speed, LOOK_MIN, LOOK_MAX))
	_changed = true

## Write the file. Errors if it cannot
func save() -> void:
	var err := _config.save(PATH)
	if err != OK:
		push_error("Settings: cannot write %s (%s)" % [PATH, error_string(err)])
		return
	_changed = false

static func window_mode(mode: String) -> DisplayServer.WindowMode:
	return _WINDOW_MODES[mode]

## Read file. Unknown display mode errors, then reads as windowed
func _load() -> void:
	_config = ConfigFile.new()
	_changed = false
	var err := _config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_error("Settings: cannot read %s (%s)" % [PATH, error_string(err)])
	var mode = _config.get_value("display", "mode", "windowed")
	if mode not in DISPLAY_MODES:
		push_error("Settings: unknown display mode '%s' in %s, using windowed" % [mode, PATH])
		_config.erase_section_key("display", "mode")
	var scale = _config.get_value("display", "render_scale", 1.0)
	if not (scale is float or scale is int) or float(scale) not in RENDER_SCALES:
		push_error("Settings: unknown render scale '%s' in %s, using 1" % [scale, PATH])
		_config.erase_section_key("display", "render_scale")

## Move the bus fader. At 0 mute the bus instead since faders have no true zero dB
func _apply(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		push_error("Settings: no audio bus named '%s'" % bus)
		return
	AudioServer.set_bus_mute(idx, linear <= 0.0)
	if linear > 0.0:
		AudioServer.set_bus_volume_linear(idx, linear)

## Stop window shrinking below base size, where every menu was laid out
func _limit_window() -> void:
	if Engine.is_embedded_in_editor():
		return
	get_window().min_size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))

func _apply_render_scale(scale: float) -> void:
	var root := get_tree().root
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = scale

## Switch window to mode. Nothing in editor's Game tab, which cannot switch
func _apply_display(mode: String) -> void:
	if Engine.is_embedded_in_editor():
		return
	var target := window_mode(mode)
	if DisplayServer.window_get_mode() != target:
		DisplayServer.window_set_mode(target)
