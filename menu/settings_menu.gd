class_name SettingsMenu
extends Control

signal closed

@onready var _page: Control = $Page
@onready var _column: VBoxContainer = $Column
@onready var _scroll: ScrollContainer = $Column/Scroll
@onready var _rows: VBoxContainer = $Column/Scroll/Rows
@onready var _display: OptionPicker = $Column/Scroll/Rows/Display/Picker
@onready var _resolution: OptionPicker = $Column/Scroll/Rows/Resolution/Picker
@onready var _vsync: OptionPicker = $Column/Scroll/Rows/VSync/Picker
@onready var _frame_cap: OptionPicker = $Column/Scroll/Rows/FrameCap/Picker
@onready var _invert_y: OptionPicker = $Column/Scroll/Rows/InvertY/Picker
@onready var _run: OptionPicker = $Column/Scroll/Rows/Run/Picker
@onready var _waypoint: OptionPicker = $Column/Scroll/Rows/Waypoint/Picker
@onready var _hints: OptionPicker = $Column/Scroll/Rows/Hints/Picker
@onready var _controls: ControlsMenu = $ControlsMenu

## Wire every slider, display picker, Controls, and Back
func _ready() -> void:
	for bus in Settings.BUSES:
		_slider(bus).value_changed.connect(_on_volume_changed.bind(bus))
	var names := PackedStringArray()
	for mode: String in Settings.DISPLAY_MODES:
		names.append(mode.capitalize())
	_display.options = names
	_display.changed.connect(_on_display_changed)
	var scales := PackedStringArray()
	for render_scale: float in Settings.RENDER_SCALES:
		scales.append("%d%%" % roundi(render_scale * 100.0))
	_resolution.options = scales
	_resolution.changed.connect(_on_resolution_changed)
	_vsync.options = PackedStringArray(["On", "Off"])
	_vsync.changed.connect(_on_vsync_changed)
	var caps := PackedStringArray()
	for cap: int in Settings.FRAME_CAPS:
		caps.append(str(cap) if cap > 0 else "Off")
	_frame_cap.options = caps
	_frame_cap.changed.connect(_on_frame_cap_changed)
	_slider("Brightness").value_changed.connect(_on_brightness_changed)
	_slider("FOV").value_changed.connect(_on_fov_changed)
	_invert_y.options = PackedStringArray(["Off", "On"])
	_invert_y.changed.connect(_on_invert_y_changed)
	_run.options = PackedStringArray(["Toggle", "Hold"])
	_run.changed.connect(_on_run_changed)
	_waypoint.options = PackedStringArray(["On", "Off"])
	_waypoint.changed.connect(_on_waypoint_changed)
	_hints.options = PackedStringArray(["On", "Off"])
	_hints.changed.connect(_on_hints_changed)
	_chain_focus()
	$Column/Buttons/Controls.pressed.connect(_on_controls_pressed)
	$Column/Buttons/Back.pressed.connect(close)
	_controls.closed.connect(_show_rows.bind(true))

## Move every slider and display picker to saved settings then show
func open() -> void:
	for bus in Settings.BUSES:
		var volume := Settings.get_volume(bus)
		_slider(bus).set_value_no_signal(volume)
		_show_percent(bus, volume)
	_display.select(Settings.DISPLAY_MODES.find(Settings.get_display_mode()))
	_resolution.select(Settings.RENDER_SCALES.find(Settings.get_render_scale()))
	_vsync.select(0 if Settings.get_vsync() else 1)
	_frame_cap.select(Settings.FRAME_CAPS.find(Settings.get_frame_cap()))
	_slider("Brightness").set_value_no_signal(Settings.get_brightness())
	_show_percent("Brightness", Settings.get_brightness())
	_slider("FOV").set_value_no_signal(Settings.get_fov())
	_show_degrees(Settings.get_fov())
	_invert_y.select(1 if Settings.get_invert_y() else 0)
	_run.select(1 if Settings.get_hold_run() else 0)
	_waypoint.select(0 if Settings.get_waypoint() else 1)
	_hints.select(0 if Settings.get_hints() else 1)
	_scroll.scroll_vertical = 0
	show()

## Write settings file, hide, then emit closed. Reopens on main page
func close() -> void:
	_controls.hide()
	_show_rows(true)
	Settings.save()
	hide()
	closed.emit()

func back() -> void:
	if _controls.visible:
		_controls.close()
	else:
		close()

## Slider of a row
func _slider(bus: String) -> HSlider:
	return _rows.get_node("%s/Slider" % bus) as HSlider

func _show_percent(bus: String, volume: float) -> void:
	(_rows.get_node("%s/Value" % bus) as Label).text = "%d%%" % roundi(volume * 100.0)

func _show_degrees(fov: float) -> void:
	(_rows.get_node("FOV/Value") as Label).text = "%d°" % roundi(fov)

func _chain_focus() -> void:
	var chain: Array[Control] = []
	for row in _rows.get_children():
		chain.append(row.get_node("Slider") if row.has_node("Slider") else row.get_node("Picker"))
	chain.append($Column/Buttons/Controls)
	for i in range(1, chain.size()):
		chain[i - 1].focus_neighbor_bottom = chain[i - 1].get_path_to(chain[i])
		chain[i].focus_neighbor_top = chain[i].get_path_to(chain[i - 1])
	var back: Button = $Column/Buttons/Back
	back.focus_neighbor_top = back.get_path_to(chain[-2])
	back.focus_neighbor_bottom = ^"."
	chain[-1].focus_neighbor_bottom = ^"."

## Apply while slider moves. Saved on close
func _on_volume_changed(value: float, bus: String) -> void:
	Settings.set_volume(bus, value)
	_show_percent(bus, value)

## Apply picked mode now. Saved on close
func _on_display_changed(index: int) -> void:
	Settings.set_display_mode(Settings.DISPLAY_MODES[index])

func _on_resolution_changed(index: int) -> void:
	Settings.set_render_scale(Settings.RENDER_SCALES[index])

func _on_vsync_changed(index: int) -> void:
	Settings.set_vsync(index == 0)

func _on_frame_cap_changed(index: int) -> void:
	Settings.set_frame_cap(Settings.FRAME_CAPS[index])

func _on_brightness_changed(value: float) -> void:
	Settings.set_brightness(value)
	_show_percent("Brightness", value)

func _on_fov_changed(value: float) -> void:
	Settings.set_fov(value)
	_show_degrees(value)

func _on_invert_y_changed(index: int) -> void:
	Settings.set_invert_y(index == 1)

func _on_run_changed(index: int) -> void:
	Settings.set_hold_run(index == 1)

func _on_waypoint_changed(index: int) -> void:
	Settings.set_waypoint(index == 0)

func _on_hints_changed(index: int) -> void:
	Settings.set_hints(index == 0)

func _on_controls_pressed() -> void:
	_show_rows(false)
	_controls.open()

func _show_rows(on: bool) -> void:
	_column.visible = on
	_page.visible = on
