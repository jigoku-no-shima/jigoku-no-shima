extends CanvasLayer

signal choice_made(index: int)

const OPTION_FONT_SIZE := 18
const OPTION_WIDTH := 300.0
const OPTION_HEIGHT := 40.0
## Option colors, matching the menu buttons
const OPTION_IDLE := Color(1, 1, 1, 0.78)
const OPTION_LIT := Color(0.067, 0.067, 0.078)
const ENTER_TIME := 0.2
const ENTER_DROP := 10.0
## A page that follows straight on from the last only fades its words
const PAGE_FADE := 0.14
## Half the width of a centered notice, narrower than a talk since notices are a line or two
const NOTICE_HALF_WIDTH := 220.0

@onready var panel: PanelContainer = $Panel
@onready var text_label: Label = $Panel/VBox/Text
@onready var option_box: VBoxContainer = $Panel/VBox/Options
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/Prompt
@onready var speaker_label: Label = $Panel/VBox/Speaker
@onready var _rule: Control = $Panel/VBox/Rule
@onready var _heading: Label = $Panel/VBox/Heading
@onready var _heading_gap: Control = $Panel/VBox/HeadingGap
@onready var _note: Control = $Panel/VBox/Note
@onready var _note_label: Label = $Panel/VBox/Note/Row/Label
@onready var _note_icon: TextureRect = $Panel/VBox/Note/Row/Icon
@onready var _box: Control = $Panel/VBox

var active: bool = false

var _options: Array[String] = []
var _selected: int = 0
# Set when this box paused the game, so it never undoes another screen's pause
var _paused_game: bool = false

# Panel layout from the scene (top of screen), restored after a centered box
var _top_anchor_top: float
var _top_anchor_bottom: float
var _top_offset_top: float
var _top_offset_bottom: float
var _top_grow: Control.GrowDirection
var _top_offset_left: float
var _top_offset_right: float
var _option_idle := StyleBoxEmpty.new()
var _option_lit := StyleBoxFlat.new()
var _tween: Tween
# Frame the box last closed, so the next page of a conversation doesn't replay the entrance
var _closed_frame := -10

func _ready() -> void:
	# Keep reading choice keys while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false
	prompt_panel.visible = false
	_top_anchor_top = panel.anchor_top
	_top_anchor_bottom = panel.anchor_bottom
	_top_offset_top = panel.offset_top
	_top_offset_bottom = panel.offset_bottom
	_top_grow = panel.grow_vertical
	_top_offset_left = panel.offset_left
	_top_offset_right = panel.offset_right
	_option_lit.bg_color = Color.WHITE
	_option_lit.set_corner_radius_all(2)

func show_prompt(text: String) -> void:
	if active:
		return
	prompt_label.text = text
	prompt_panel.visible = true

func hide_prompt() -> void:
	prompt_panel.visible = false

## centered puts the box in the middle of the screen instead of the top, for notices.
## heading is a large title above the words, and note a small line under them, such as rewards.
## note_icon sits at the end of the note, like the coin after a coin reward
func show_dialogue(prompt: String, options: Array[String], speaker: String = "", centered: bool = false, heading: String = "", note: String = "", note_icon: Texture2D = null) -> void:
	if options.is_empty():
		push_error("Dialogue.show_dialogue: needs at least one option")
		return

	hide_prompt()
	_place_panel(centered)
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	_rule.visible = speaker != ""
	_heading.text = heading
	_heading.visible = heading != ""
	_heading_gap.visible = heading != "" and prompt != ""
	text_label.text = prompt
	text_label.visible = prompt != ""
	_note_label.text = note
	_note_icon.texture = note_icon
	_note_icon.visible = note_icon != null
	_note.visible = note != ""

	_options = options.duplicate()
	_selected = 0

	for child in option_box.get_children():
		option_box.remove_child(child)
		child.queue_free()

	for i in _options.size():
		var label := Label.new()
		label.text = _options[i]
		label.custom_minimum_size = Vector2(OPTION_WIDTH, OPTION_HEIGHT)
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		label.add_theme_font_size_override("font_size", OPTION_FONT_SIZE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		option_box.add_child(label)

	_refresh()
	panel.visible = true
	active = true
	_play_enter(Engine.get_process_frames() - _closed_frame <= 1)
	# Freeze the world while talking, so enemies cannot attack
	if not get_tree().paused:
		get_tree().paused = true
		_paused_game = true

## Hide box then unpause, before any choice handler opens another screen
func hide_dialogue() -> void:
	panel.visible = false
	active = false
	_closed_frame = Engine.get_process_frames()
	if _paused_game:
		_paused_game = false
		get_tree().paused = false

func _place_panel(centered: bool) -> void:
	if centered:
		# Anchor to the screen's middle and grow both ways, so the box stays centered at any size
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_top = 0.0
		panel.offset_bottom = 0.0
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.offset_left = -NOTICE_HALF_WIDTH
		panel.offset_right = NOTICE_HALF_WIDTH
	else:
		panel.anchor_top = _top_anchor_top
		panel.anchor_bottom = _top_anchor_bottom
		panel.offset_top = _top_offset_top
		panel.offset_bottom = _top_offset_bottom
		panel.grow_vertical = _top_grow
		panel.offset_left = _top_offset_left
		panel.offset_right = _top_offset_right

func _refresh() -> void:
	var labels := option_box.get_children()
	for i in mini(labels.size(), _options.size()):
		var label: Label = labels[i]
		var lit := i == _selected
		label.add_theme_stylebox_override(&"normal", _option_lit if lit else _option_idle)
		label.add_theme_color_override(&"font_color", OPTION_LIT if lit else OPTION_IDLE)

## Drop in and fade up when the box opens. A follow-on page only fades its words in
func _play_enter(follow_on: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if follow_on:
		panel.modulate.a = 1.0
		panel.offset_transform_position = Vector2.ZERO
		_box.modulate.a = 0.0
		_tween.tween_property(_box, ^"modulate:a", 1.0, PAGE_FADE)
		return
	_box.modulate.a = 1.0
	panel.modulate.a = 0.0
	panel.offset_transform_position = Vector2(0, -ENTER_DROP)
	_tween.tween_property(panel, ^"modulate:a", 1.0, ENTER_TIME * 0.7)
	_tween.tween_property(panel, ^"offset_transform_position", Vector2.ZERO, ENTER_TIME)

func _input(event: InputEvent) -> void:
	if not active:
		return

	if event.is_action_pressed("ui_up"):
		_selected = posmod(_selected - 1, _options.size())
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_selected = posmod(_selected + 1, _options.size())
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var chosen := _selected
		hide_dialogue()
		choice_made.emit(chosen)
		get_viewport().set_input_as_handled()
