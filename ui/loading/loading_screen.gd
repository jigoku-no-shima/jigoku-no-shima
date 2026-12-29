## Full screen "Loading" overlay, in the same look as the menus: whatever is behind it blurred and
## darkened (the title screen's island), a spaced title over the line and diamond rule, and a thin
## progress line under it.
## Shown while Save loads the game in the background. Sits above everything and swallows input,
## so the menu under it can't be used. Save adds it to the root, so it stays up across the
## scene change until close() fades it out.
extends CanvasLayer

const MENU_THEME := preload("res://menu/menu_theme.tres")
const MENU_RULE := preload("res://menu/menu_rule.tscn")
const BLUR := preload("res://menu/blur.gdshader")
## Like the title screen's blur, a little darker so the menu under it fades back
const BLUR_AMOUNT := 3.0
const BLUR_BRIGHTNESS := 0.35
const BLUR_SATURATION := 0.8
## Matches the rule's side lines
const TRACK_COLOR := Color(1, 1, 1, 0.15)
const FILL_COLOR := Color(1, 1, 1, 0.7)
const BAR_SIZE := Vector2(220, 1)
## How fast the line catches up with the real progress, per second
const CATCH_UP := 4.0
const FADE_TIME := 0.35
const CREEP := 0.12
const DRAW_EVERY_USEC := 33000
const UNLIT_FRAMES := 2
const FLAME_LONGEST := 0.05
const FLAME_EASE := 0.15

var _screen: Control
var _fill: ColorRect
var _target := 0.0
var _shown := 0.0
var _ceiling := 0.0
var covered := false
var _drawn := 0
var _unlit_frames := 0
var _moved := 0
var _flame: ShaderMaterial
var _flame_clock := 0.0
var _flame_step := 1.0 / 60.0
var _backdrop: TextureRect
var _hover_check: InputEventMouseMotion # Let through _input, so the GUI moves hover onto this screen

func _init() -> void:
	layer = 120
	# Keeps drawing and fading while the game pauses itself (the opening does)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	# Fresh copy of the screen for the blur to read. Without it the Compatibility renderer (web)
	# hands the blur an older copy, taken before the menu's buttons were drawn
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	_screen = Control.new()
	_screen.theme = MENU_THEME
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	_backdrop = TextureRect.new()
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.hide()
	add_child(_backdrop)
	move_child(_backdrop, 0)
	var blur := ColorRect.new()
	var blur_material := ShaderMaterial.new()
	blur_material.shader = BLUR
	blur_material.set_shader_parameter(&"blur", BLUR_AMOUNT)
	blur_material.set_shader_parameter(&"brightness", BLUR_BRIGHTNESS)
	blur_material.set_shader_parameter(&"saturation", BLUR_SATURATION)
	blur.material = blur_material
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(blur)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 0)
	center.add_child(column)
	var title := Label.new()
	title.text = "Loading"
	title.uppercase = true
	title.theme_type_variation = &"MenuTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var rule := MENU_RULE.instantiate()
	column.add_child(rule)
	var ink := rule.get_node(^"Line/Ink") as CanvasItem
	_flame = ink.material.duplicate()
	_flame.set_shader_parameter(&"clock", _flame_clock)
	ink.material = _flame
	var track := ColorRect.new()
	track.color = TRACK_COLOR
	track.custom_minimum_size = BAR_SIZE
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(track)
	_fill = ColorRect.new()
	_fill.color = FILL_COLOR
	_fill.size = BAR_SIZE
	track.add_child(_fill)
	RenderingServer.frame_post_draw.connect(_on_drawn)
	_screen.modulate.a = 0.0
	_unlight_menu.call_deferred()

## The button just pressed keeps its highlight while it has focus or the mouse sits on it, and
## would glow through the blur. Drop focus, and send a mouse move so hover lands on this screen
func _unlight_menu() -> void:
	var viewport := get_viewport()
	viewport.gui_release_focus()
	_hover_check = InputEventMouseMotion.new()
	_hover_check.position = viewport.get_mouse_position()
	_hover_check.global_position = _hover_check.position
	viewport.push_input(_hover_check, true)
	_hover_check = null

## Share loaded so far, 0 to 1. The line eases toward it, then creeps toward ceiling
func set_progress(value: float, ceiling := 0.0) -> void:
	_target = clampf(value, _target, 1.0)
	_ceiling = ceiling

func _process(_delta: float) -> void:
	_move_line()

func _on_drawn() -> void:
	_drawn = Time.get_ticks_usec()
	_unlit_frames += 1
	if _unlit_frames == UNLIT_FRAMES:
		cover()

func _move_line() -> void:
	var now := Time.get_ticks_usec()
	var delta := (now - _moved) / 1e6 if _moved > 0 else 0.0
	_moved = now
	_shown = move_toward(_shown, _target, CATCH_UP * delta) if _shown < _target else lerpf(_shown, maxf(_ceiling, _shown), 1.0 - exp(-CREEP * delta))
	_flame_step = lerpf(_flame_step, minf(delta, FLAME_LONGEST), FLAME_EASE)
	_flame_clock += _flame_step
	_flame.set_shader_parameter(&"clock", _flame_clock)
	RenderingServer.canvas_item_set_transform(_fill.get_canvas_item(), Transform2D(0.0, Vector2(_shown, 1.0), 0.0, Vector2.ZERO))

func draw_now() -> void:
	var waited := Time.get_ticks_usec() - _drawn
	if waited < DRAW_EVERY_USEC:
		return
	_move_line()
	RenderingServer.force_draw(true, waited / 1e6)

func cover() -> void:
	if covered:
		return
	covered = true
	if _unlit_frames >= UNLIT_FRAMES and DisplayServer.get_name() != "headless":
		_backdrop.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
		_backdrop.show()
	_screen.modulate.a = 1.0

## Keys and buttons go nowhere while loading
func _input(event: InputEvent) -> void:
	if event == _hover_check:
		return
	get_viewport().set_input_as_handled()

## Fade out, then free itself
func close() -> void:
	set_process_input(false)
	var tween := create_tween()
	tween.tween_property(_screen, ^"modulate:a", 0.0, FADE_TIME)
	tween.parallel().tween_property(_backdrop, ^"modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)
