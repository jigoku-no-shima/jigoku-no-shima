extends Button

const TALL := 150.0
const SMALL_TALL := 71.0
const WORDS_TALL := 66.0
const WORDS_LEFT := 10.0
const SMALL_PICTURE := 84.0
const WIDE := 300.0
const SMALL_WIDE := 120.0
const SMALL_RAGGED := 0.4
const NARROW_FONT := preload("res://menu/fonts/ReggaeOne-Regular.ttf")
const NAME_SIZE := 18
const SMALL_NAME_SIZE := 13
const LIT := Color(0.067, 0.067, 0.078)
const DIM := 0.82
const LIT_ROOM := Vector2(10.0, -1.0)
const LIT_PAD := 32.0
const TRACKED_RADIUS := 4.5
const TRACKED_WIDTH := 1.5
const TRACKED_GAP := 18.0

@onready var _picture: Control = $Picture
@onready var _words: Control = $Words
@onready var _name: Label = $Words/Name
@onready var _ink: Control = $Words/Name/Ink
@onready var _step: Label = $Words/Step

var tracked := false:
	set(value):
		tracked = value
		queue_redraw()

func _ready() -> void:
	_ink.set_instance_shader_parameter(&"fire", 1.0)
	_ink.draw.connect(_draw_lit)
	_name.resized.connect(_ink.queue_redraw)
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(_light)
	_light()

func fill(id: StringName, clouds: PackedVector4Array) -> void:
	_name.text = Missions.get_mission(id).title
	_step.text = Missions.step_text(id, Missions.step_number(id))
	_picture.show_place(id, clouds)

func shrink(small: bool) -> void:
	custom_minimum_size.y = SMALL_TALL if small else TALL
	_picture.anchor_right = 0.0 if small else 1.0
	_picture.offset_right = SMALL_PICTURE if small else 0.0
	_picture.offset_bottom = 0.0 if small else -WORDS_TALL
	_picture.wide = SMALL_WIDE if small else WIDE
	(_picture.material as ShaderMaterial).set_shader_parameter(&"ragged", SMALL_RAGGED if small else 1.0)
	_words.anchor_top = 0.0 if small else 1.0
	_words.offset_top = 5.0 if small else -WORDS_TALL
	_words.offset_left = WORDS_LEFT + (SMALL_PICTURE if small else 0.0)
	_name.add_theme_font_size_override(&"font_size", SMALL_NAME_SIZE if small else NAME_SIZE)
	_name.remove_theme_font_override(&"font")
	if small or _name_wide() > custom_minimum_size.x - WORDS_LEFT:
		_name.add_theme_font_override(&"font", NARROW_FONT)
	_ink.queue_redraw()
	queue_redraw()

func _light() -> void:
	var lit := has_focus() or is_hovered()
	_ink.visible = lit
	_picture.modulate = Color.WHITE if lit else Color(DIM, DIM, DIM)
	if lit:
		_name.add_theme_color_override(&"font_color", LIT)
	else:
		_name.remove_theme_color_override(&"font_color")

func _name_wide() -> float:
	return _name.get_theme_font(&"font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size(&"font_size")).x

func _draw_lit() -> void:
	var box := Vector2(_name_wide(), _name.size.y) + LIT_ROOM * 2.0
	_ink.set_instance_shader_parameter(&"box", box)
	_ink.draw_rect(Rect2(-LIT_ROOM, box).grow(LIT_PAD), Color.WHITE)

func _draw() -> void:
	if not tracked:
		return
	var at := _words.position + Vector2(minf(_name_wide() + TRACKED_GAP, _words.size.x - TRACKED_RADIUS), _name.size.y / 2.0)
	draw_polyline(StepMarker.diamond(at, TRACKED_RADIUS), Color.WHITE, TRACKED_WIDTH, true)
