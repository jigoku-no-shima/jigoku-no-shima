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
## The name brushes in on its stroke, then the stroke catches fire
const NAME_SWEEP := 0.24
const NAME_FIRE := 0.35
const NAME_ROOM := 92.0
const NAME_TALL := 40.0
const NAME_PAD := 64.0
const BOX_TOP := 26.0
const SPARED := 0.2
const ITEM_TIME := 0.45
const ICON_ROOM := 138.0
const ICON_SIZE := Vector2(104, 104)
const PICTURE_ROOM := 262.0
const PICTURE_SIZE := Vector2(330, 248)

@onready var panel: PanelContainer = $Panel
@onready var text_label: Label = $Panel/VBox/Text
@onready var option_box: VBoxContainer = $Panel/VBox/Options
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: KeyWords = $PromptPanel/Prompt
@onready var speaker_label: Label = $Panel/VBox/Speaker
@onready var _name_ink: ColorRect = $Panel/VBox/Speaker/Ink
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
var _still_foes: Array[Array] = []
var _listener: Player
var _shown_at := 0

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
	if _listener != null and not active and Engine.get_process_frames() - _closed_frame > 1:
		_free_foes()
	if _mouse_mode_before == Input.MOUSE_MODE_VISIBLE or active or get_tree().paused or Engine.get_process_frames() - _closed_frame <= 1:
		return
	if get_tree().get_first_node_in_group(&"player") != null:
		Input.set_mouse_mode(_mouse_mode_before)
	_mouse_mode_before = Input.MOUSE_MODE_VISIBLE

func show_prompt(text: String) -> void:
	if active:
		return
	prompt_label.show_words(text)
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
	_heading.text = heading
	_heading.visible = heading != ""
	_heading_gap.visible = heading != "" and prompt != ""
	text_label.text = prompt
	text_label.visible = prompt != "" and item.is_empty()
	_show_item(item)
	_fit_name()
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
	if get_tree().paused:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if speaker != "" and not centered and player != null and player.is_talking:
		_hold_foes(player)
		return
	get_tree().paused = true
	_paused_game = true

## Keeps the box back while the picture settles on a boss
func wait_for_view(seconds: float) -> void:
	panel.visible = false
	var turn := Engine.get_process_frames()
	_shown_at = turn
	await get_tree().create_timer(seconds).timeout
	if active and _shown_at == turn and not panel.visible:
		panel.visible = true
		_clicks_from_msec = Time.get_ticks_msec() + CLICK_DELAY_MSEC
		_play_enter(false)

func _physics_process(_delta: float) -> void:
	if is_instance_valid(_listener) and active:
		_listener.hurtbox.spare(SPARED)

## True while a talk keeps the enemies still and the rest of the world going
func holds_foes() -> bool:
	return _listener != null

func _hold_foes(player: Player) -> void:
	_listener = player
	player.hurtbox.spare(SPARED)
	for foe in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if _still_foes.any(func(still: Array) -> bool: return is_same(still[0], foe)) or (foe.has_method(&"is_awake") and not foe.call(&"is_awake")):
			continue
		_still_foes.append([foe, foe.process_mode])
		foe.process_mode = Node.PROCESS_MODE_DISABLED

func _free_foes() -> void:
	_listener = null
	for still in _still_foes:
		if is_instance_valid(still[0]):
			still[0].process_mode = still[1]
	_still_foes.clear()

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

## Size the stroke to the name. It hangs over the box's top edge, so the box needs no room above it
func _fit_name() -> void:
	var named := speaker_label.visible
	panel.get_theme_stylebox(&"panel").content_margin_top = 0.0 if named else BOX_TOP
	if not named:
		return
	var words := speaker_label.get_theme_font(&"font").get_string_size(speaker_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, speaker_label.get_theme_font_size(&"font_size")).x
	var box := Vector2(words + NAME_ROOM, NAME_TALL)
	_name_ink.offset_left = -box.x / 2.0 - NAME_PAD
	_name_ink.offset_right = box.x / 2.0 + NAME_PAD
	_set_name_ink(box, &"box")

func _set_name_ink(value: Variant, part: StringName) -> void:
	(_name_ink.material as ShaderMaterial).set_shader_parameter(part, value)

func _show_item(item: Dictionary) -> void:
	_item.visible = not item.is_empty()
	if item.is_empty():
		return
	speaker_label.text = "Obtained"
	speaker_label.show()
	_item_picture.visible = item["icon"] != null
	var picture: Texture2D = item.get("picture")
	_item_icon.texture = picture if picture != null else item["icon"]
	_item_picture.custom_minimum_size.y = PICTURE_ROOM if picture != null else ICON_ROOM
	_size_icon(PICTURE_SIZE if picture != null else ICON_SIZE)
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

func _size_icon(wanted: Vector2) -> void:
	_item_icon.offset_left = -wanted.x / 2.0
	_item_icon.offset_top = -wanted.y / 2.0
	_item_icon.offset_right = wanted.x / 2.0
	_item_icon.offset_bottom = wanted.y / 2.0
	_item_icon.pivot_offset = wanted / 2.0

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
		_set_name_ink(1.0, &"sweep")
		_set_name_ink(1.0, &"fire")
		_box.modulate.a = 0.0
		_tween.tween_property(_box, ^"modulate:a", 1.0, PAGE_FADE)
		return
	_box.modulate.a = 1.0
	_tween.tween_method(_set_name_ink.bind(&"sweep"), 0.0, 1.0, NAME_SWEEP)
	_tween.tween_method(_set_name_ink.bind(&"fire"), 0.0, 1.0, NAME_FIRE).set_delay(NAME_SWEEP * 0.6)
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

func _is_first(event: InputEvent, action: StringName) -> bool:
	return not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(action, event)

func _input(event: InputEvent) -> void:
	if not active or not panel.visible:
		return

	if event.is_action_pressed("ui_up"):
		if _is_first(event, &"ui_up"):
			_step(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		if _is_first(event, &"ui_down"):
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
