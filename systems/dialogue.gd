extends CanvasLayer

signal choice_made(index: int)

const OPTION_FONT_SIZE := 26

@onready var panel: PanelContainer = $Panel
@onready var text_label: Label = $Panel/Margin/VBox/Text
@onready var option_box: VBoxContainer = $Panel/Margin/VBox/Options
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/PromptMargin/Prompt
@onready var speaker_label: Label = $Panel/Margin/VBox/Speaker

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

func show_prompt(text: String) -> void:
	if active:
		return
	prompt_label.text = text
	prompt_panel.visible = true

func hide_prompt() -> void:
	prompt_panel.visible = false

## centered puts the box in the middle of the screen instead of the top, for notices
func show_dialogue(prompt: String, options: Array[String], speaker: String = "", centered: bool = false) -> void:
	if options.is_empty():
		push_error("Dialogue.show_dialogue: needs at least one option")
		return

	hide_prompt()
	_place_panel(centered)
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	text_label.text = prompt

	_options = options.duplicate()
	_selected = 0

	for child in option_box.get_children():
		option_box.remove_child(child)
		child.queue_free()

	for i in _options.size():
		var label := Label.new()
		label.add_theme_font_size_override("font_size", OPTION_FONT_SIZE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		option_box.add_child(label)

	_refresh()
	panel.visible = true
	active = true
	# Freeze the world while talking, so enemies cannot attack
	if not get_tree().paused:
		get_tree().paused = true
		_paused_game = true

## Hide box then unpause, before any choice handler opens another screen
func hide_dialogue() -> void:
	panel.visible = false
	active = false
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
	else:
		panel.anchor_top = _top_anchor_top
		panel.anchor_bottom = _top_anchor_bottom
		panel.offset_top = _top_offset_top
		panel.offset_bottom = _top_offset_bottom
		panel.grow_vertical = _top_grow

func _refresh() -> void:
	var labels := option_box.get_children()
	for i in mini(labels.size(), _options.size()):
		var label: Label = labels[i]
		if i == _selected:
			label.text = "> %s" % _options[i]
			label.modulate = Color(0.45, 1.0, 0.45)
		else:
			label.text = "   %s" % _options[i]
			label.modulate = Color(1.0, 1.0, 1.0)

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
