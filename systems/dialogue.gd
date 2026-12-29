extends CanvasLayer

signal choice_made(index: int)

const OPTION_WIDTH := 300.0
const OPTION_HEIGHT := 40.0
const OPTION_STATES: Dictionary[StringName, StringName] = {
	&"normal": &"font_color",
	&"hover": &"font_hover_color",
	&"pressed": &"font_pressed_color",
	&"hover_pressed": &"font_hover_pressed_color",
}
const CLICK_DELAY_MSEC := 350
const ENTER_TIME := 0.2
const ENTER_DROP := 10.0
## A page that follows straight on from the last only fades its words
const PAGE_FADE := 0.14
## Half the width of a centered notice, narrower than a talk since notices are a line or two
const NOTICE_HALF_WIDTH := 220.0
const NOTICE_ALPHA := 0.85
const TALK_ALPHA := 0.62
const ITEM_TIME := 0.45

@onready var panel: PanelContainer = $Panel
@onready var text_label: Label = $Panel/VBox/Text
@onready var option_box: VBoxContainer = $Panel/VBox/Options
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/Prompt
@onready var speaker_label: Label = $Panel/VBox/Speaker
@onready var _rule: Control = $Panel/VBox/Rule
@onready var _heading: Label = $Panel/VBox/Heading
@onready var _heading_gap: Control = $Panel/VBox/HeadingGap
@onready var _item: Control = $Panel/VBox/Item
@onready var _item_picture: Control = $Panel/VBox/Item/Picture
@onready var _item_glow: Control = $Panel/VBox/Item/Picture/Glow
@onready var _item_icon: TextureRect = $Panel/VBox/Item/Picture/Icon
@onready var _item_name: Label = $Panel/VBox/Item/Name
@onready var _item_amount: Label = $Panel/VBox/Item/Amount
@onready var _note: Control = $Panel/VBox/Note
@onready var _note_label: Label = $Panel/VBox/Note/Row/Label
@onready var _note_icon: TextureRect = $Panel/VBox/Note/Row/Icon
@onready var _box: Control = $Panel/VBox
@onready var sounds: Node = $MenuSounds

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
var _tween: Tween
var _item_tween: Tween
# Frame the box last closed, so the next page of a conversation doesn't replay the entrance
var _closed_frame := -10
var _is_notice := false
var _clicks_from_msec := 0
var _mouse_mode_before := Input.MOUSE_MODE_VISIBLE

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

func _process(_delta: float) -> void:
	if _mouse_mode_before == Input.MOUSE_MODE_VISIBLE or active or get_tree().paused or Engine.get_process_frames() - _closed_frame <= 1:
		return
	if get_tree().get_first_node_in_group(&"player") != null:
		Input.set_mouse_mode(_mouse_mode_before)
	_mouse_mode_before = Input.MOUSE_MODE_VISIBLE

func show_prompt(text: String) -> void:
	if active:
		return
	prompt_label.text = text
	prompt_panel.visible = true

func hide_prompt() -> void:
	prompt_panel.visible = false

## centered puts the box in the middle of the screen instead of the top, for notices.
## heading is a large title above the words, and note a small line under them, such as rewards.
## note_icon sits at the end of the note, like the coin after a coin reward.
## item shows a picture, name and amount in place of the words (see Missions._item_popup)
func show_dialogue(prompt: String, options: Array[String], speaker: String = "", centered: bool = false, heading: String = "", note: String = "", note_icon: Texture2D = null, item: Dictionary = {}) -> void:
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
	text_label.visible = prompt != "" and item.is_empty()
	_show_item(item)
	_note_label.text = note
	_note_icon.texture = note_icon
	_note_icon.visible = note_icon != null
	_note.visible = note != ""

	_options = options.duplicate()
	_selected = 0
	_is_notice = options.size() == 1 and (centered or heading != "")

	for child in option_box.get_children():
		option_box.remove_child(child)
		child.queue_free()

	for i in _options.size():
		var button := Button.new()
		button.text = _options[i]
		button.custom_minimum_size = Vector2(OPTION_WIDTH, OPTION_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(_select.bind(i))
		button.pressed.connect(_choose.bind(i))
		option_box.add_child(button)

	_refresh()
	panel.visible = true
	active = true
	var follow_on := Engine.get_process_frames() - _closed_frame <= 1
	_play_enter(follow_on)
	if not follow_on:
		_clicks_from_msec = Time.get_ticks_msec() + CLICK_DELAY_MSEC
	sounds.delay_hover()
	shade_hud(true)
	if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		_mouse_mode_before = Input.get_mouse_mode()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Freeze the world while talking, so enemies cannot attack
	if not get_tree().paused:
		get_tree().paused = true
		_paused_game = true

## Hide box then unpause, before any choice handler opens another screen
func hide_dialogue() -> void:
	panel.visible = false
	active = false
	shade_hud(false)
	_closed_frame = Engine.get_process_frames()
	if _paused_game:
		_paused_game = false
		get_tree().paused = false

func shade_hud(on: bool) -> void:
	for hud in get_tree().get_nodes_in_group(&"hud"):
		(hud.get_node(^"MissionTracker") as CanvasItem).modulate.a = 0.0 if on else 1.0
		(hud.get_node(^"Banner") as CanvasItem).self_modulate.a = 0.0 if on else 1.0

func _place_panel(centered: bool) -> void:
	var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	box.bg_color.a = NOTICE_ALPHA if centered else TALK_ALPHA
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

func _show_item(item: Dictionary) -> void:
	_item.visible = not item.is_empty()
	if item.is_empty():
		return
	speaker_label.text = "Obtained"
	speaker_label.show()
	_item_picture.visible = item["icon"] != null
	_item_icon.texture = item["icon"]
	_item_icon.self_modulate = item["color"]
	_item_name.text = item["name"]
	_item_amount.text = "\u00d7%d" % item["amount"]
	_item_amount.visible = item["amount"] > 1
	if _item_tween:
		_item_tween.kill()
	_item_icon.scale = Vector2.ONE * 0.4
	_item_icon.modulate.a = 0.0
	_item_glow.scale = Vector2.ONE * 0.3
	_item_glow.modulate.a = 0.0
	_item_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_item_tween.tween_property(_item_icon, ^"scale", Vector2.ONE, ITEM_TIME).set_trans(Tween.TRANS_BACK)
	_item_tween.tween_property(_item_icon, ^"modulate:a", 1.0, ITEM_TIME * 0.4)
	_item_tween.tween_property(_item_glow, ^"scale", Vector2.ONE, ITEM_TIME * 1.6).set_trans(Tween.TRANS_CUBIC)
	_item_tween.tween_property(_item_glow, ^"modulate:a", 1.0, ITEM_TIME)
	for words: Label in [_item_name, _item_amount]:
		words.modulate.a = 0.0
		_item_tween.tween_property(words, ^"modulate:a", 1.0, ITEM_TIME * 0.6).set_delay(ITEM_TIME * 0.35)

func _refresh() -> void:
	for i in option_box.get_child_count():
		var button: Button = option_box.get_child(i)
		var lit := i == _selected
		var box := panel.get_theme_stylebox(&"focus" if lit else &"normal", &"Button")
		var color := panel.get_theme_color(&"font_focus_color" if lit else &"font_color", &"Button")
		for state in OPTION_STATES:
			button.add_theme_stylebox_override(state, box)
			button.add_theme_color_override(OPTION_STATES[state], color)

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

func _step(by: int) -> void:
	if _options.size() > 1:
		sounds.move()
	_select(posmod(_selected + by, _options.size()))

func _select(index: int) -> void:
	_selected = index
	_refresh()

func _point_at(spot: Vector2) -> void:
	for i in option_box.get_child_count():
		if i != _selected and (option_box.get_child(i) as Control).get_global_rect().has_point(spot):
			_select(i)

func _choose(index: int) -> void:
	hide_dialogue()
	choice_made.emit(index)

func _input(event: InputEvent) -> void:
	if not active:
		return

	if event.is_action_pressed("ui_up"):
		_step(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_step(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		sounds.confirm()
		_choose(_selected)
		get_viewport().set_input_as_handled()
	elif _is_notice and event.is_action_pressed("ui_cancel"):
		sounds.back()
		_choose(0)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.screen_relative != Vector2.ZERO:
		_point_at(event.position)
	elif event is InputEventMouseButton and event.pressed and Time.get_ticks_msec() < _clicks_from_msec:
		get_viewport().set_input_as_handled()
