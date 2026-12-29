extends Node

signal fov_changed(fov: float)
signal bindings_changed

const PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "Ambience", "SFX"]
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
const FRAME_CAPS := [0, 30, 60, 120, 144]
const BRIGHTNESS_MIN := 0.5
const BRIGHTNESS_MAX := 1.5
const FOV_MIN := 60.0
const FOV_MAX := 100.0
const FOV_DEFAULT := 75.0

var _config := ConfigFile.new()
# Changed since last write? Window close saves only then
var _changed := false
var _set_vsync_mode: Callable = DisplayServer.window_set_vsync_mode

## Read file then apply volumes, display, frame pacing and bindings. No file means full volume, windowed
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	for bus in BUSES:
		_apply(bus, get_volume(bus))
	_limit_window()
	_apply_display(get_display_mode())
	_apply_render_scale(get_render_scale())
	_apply_vsync(get_vsync())
	Engine.max_fps = get_frame_cap()
	_keep_old_dodge()
	_apply_bindings()
	get_tree().node_added.connect(_on_node_added)

func _process(_delta: float) -> void:
	AudioServer.lock()
	AudioServer.unlock()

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

func get_vsync() -> bool:
	return _config.get_value("display", "vsync", true) != false

func set_vsync(on: bool) -> void:
	_config.set_value("display", "vsync", on)
	_changed = true
	_apply_vsync(on)

func get_frame_cap() -> int:
	var cap = _config.get_value("display", "frame_cap", 0)
	return cap if cap is int and cap in FRAME_CAPS else 0

func set_frame_cap(cap: int) -> void:
	if cap not in FRAME_CAPS:
		push_error("Settings: unknown frame cap %s" % cap)
		return
	_config.set_value("display", "frame_cap", cap)
	_changed = true
	Engine.max_fps = cap

func get_brightness() -> float:
	return clampf(float(_config.get_value("display", "brightness", 1.0)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)

func set_brightness(value: float) -> void:
	_config.set_value("display", "brightness", clampf(value, BRIGHTNESS_MIN, BRIGHTNESS_MAX))
	_changed = true
	for world in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_brighten(world)

func get_fov() -> float:
	return clampf(float(_config.get_value("display", "fov", FOV_DEFAULT)), FOV_MIN, FOV_MAX)

func set_fov(fov: float) -> void:
	fov = clampf(fov, FOV_MIN, FOV_MAX)
	_config.set_value("display", "fov", fov)
	_changed = true
	fov_changed.emit(fov)

func get_look_speed(device: String) -> float:
	return clampf(float(_config.get_value("controls", device, 1.0)), LOOK_MIN, LOOK_MAX)

func set_look_speed(device: String, speed: float) -> void:
	if device not in LOOK_DEVICES:
		push_error("Settings: unknown look device '%s'" % device)
		return
	_config.set_value("controls", device, clampf(speed, LOOK_MIN, LOOK_MAX))
	_changed = true

func get_invert_y() -> bool:
	return _config.get_value("controls", "invert_y", false) == true

func set_invert_y(on: bool) -> void:
	_config.set_value("controls", "invert_y", on)
	_changed = true

func get_hold_run() -> bool:
	return _config.get_value("controls", "hold_run", false) == true

func set_hold_run(on: bool) -> void:
	_config.set_value("controls", "hold_run", on)
	_changed = true

func get_waypoint() -> bool:
	return _config.get_value("display", "waypoint", true) != false

func set_waypoint(on: bool) -> void:
	_config.set_value("display", "waypoint", on)
	_changed = true

func set_binding(action: StringName, pad: bool, event: InputEvent) -> void:
	var data := _event_data(event)
	_config.set_value("bindings", "%s/%s" % [action, "pad" if pad else "keys"], data)
	_changed = true
	_bind(action, pad, _event_from(data))
	bindings_changed.emit()

func reset_bindings() -> void:
	for action in InputMap.get_actions():
		var setting := "input/%s" % action
		if not ProjectSettings.has_setting(setting):
			continue
		InputMap.action_erase_events(action)
		for event: InputEvent in ProjectSettings.get_setting(setting)["events"]:
			InputMap.action_add_event(action, event)
	if _config.has_section("bindings"):
		_config.erase_section("bindings")
	_changed = true
	bindings_changed.emit()

func get_hints() -> bool:
	return _config.get_value("game", "hints", true) != false

func set_hints(on: bool) -> void:
	_config.set_value("game", "hints", on)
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

static func is_pad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

## Read file. Unknown display mode errors, then reads as windowed
func _load() -> void:
	_config = ConfigFile.new()
	_changed = false
	var text := FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else ""
	if text.contains("Object") or text.contains("Resource"):
		push_error("Settings: %s holds more than plain values, using defaults" % PATH)
	else:
		var err := _config.parse(text)
		if err != OK:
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

func _apply_vsync(on: bool) -> void:
	_set_vsync_mode.call(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)

## Leave dodge on its old key if a saved binding already uses the new one
func _keep_old_dodge() -> void:
	if not _config.has_section("bindings"):
		return
	for key in _config.get_section_keys("bindings"):
		var data = _config.get_value("bindings", key)
		if data is Dictionary and int(data.get("key", KEY_NONE)) == KEY_CTRL:
			_bind(&"dodge", false, _event_from({"key": KEY_F}))

func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_brighten(node)

func _brighten(world: WorldEnvironment) -> void:
	if world.camera_attributes == null:
		world.camera_attributes = CameraAttributesPractical.new()
	world.camera_attributes.exposure_multiplier = get_brightness()

func _apply_bindings() -> void:
	if not _config.has_section("bindings"):
		return
	_keep_old_interact()
	for key in _config.get_section_keys("bindings"):
		var action := StringName(key.get_slice("/", 0))
		var side := key.get_slice("/", 1)
		var data = _config.get_value("bindings", key)
		if not InputMap.has_action(action) or side not in ["keys", "pad"] or not data is Dictionary:
			push_error("Settings: unknown binding '%s' in %s" % [key, PATH])
			continue
		_bind(action, side == "pad", _event_from(data))

## Leave interact on its old key if a saved binding already uses the new one
func _keep_old_interact() -> void:
	if _config.has_section_key("bindings", "interact/keys"):
		return
	for key in _config.get_section_keys("bindings"):
		var data = _config.get_value("bindings", key)
		if data is Dictionary and int(data.get("key", KEY_NONE)) == KEY_E:
			_bind(&"interact", false, _event_from({"key": KEY_T}))
			return

func _bind(action: StringName, pad: bool, event: InputEvent) -> void:
	for old in InputMap.action_get_events(action):
		if is_pad(old) == pad:
			InputMap.action_erase_event(action, old)
	if event != null:
		InputMap.action_add_event(action, event)

static func _event_data(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {"key": event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode}
	if event is InputEventMouseButton:
		return {"mouse": event.button_index}
	if event is InputEventJoypadButton:
		return {"button": event.button_index}
	if event is InputEventJoypadMotion:
		return {"axis": event.axis, "value": -1.0 if event.axis_value < 0.0 else 1.0}
	return {}

static func _event_from(data: Dictionary) -> InputEvent:
	var event: InputEvent
	if data.has("key"):
		event = InputEventKey.new()
		event.physical_keycode = int(data["key"])
	elif data.has("mouse"):
		event = InputEventMouseButton.new()
		event.button_index = int(data["mouse"])
	elif data.has("button"):
		event = InputEventJoypadButton.new()
		event.button_index = int(data["button"])
	elif data.has("axis"):
		event = InputEventJoypadMotion.new()
		event.axis = int(data["axis"])
		event.axis_value = -1.0 if float(data.get("value", 1.0)) < 0.0 else 1.0
	else:
		return null
	event.device = -1
	return event
