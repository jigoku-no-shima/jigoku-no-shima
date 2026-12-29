extends CanvasLayer

const ROW_SCENE := preload("res://systems/missions/mission_row.tscn")
const CARD_SCENE := preload("res://systems/missions/mission_card.tscn")
const Card := preload("res://systems/missions/mission_card.gd")
const CARD_COLUMNS := 2
const LARGE_CARDS := 2
const DONE_COLUMNS := 3
const DONE_TALL := 30.0
const DONE_ROWS := 5
const ROW_ROOM := 6.0
const LIST_TITLE := 34.0
const DONE_SHIFT := -10.0
const OPEN_TIME := 0.85
const WORDS_TIME := 0.3
const WORDS_DELAY := 0.5
const SWAP_TIME := 0.18
const STAMP_DELAY := 0.08
const STAMP_TIME := 0.16
const STAMP_FROM := 2.1
const UNTRACK_PITCH := 0.8
const SEAL_COLOR := Color(0.62, 0.06, 0.05, 0.95)
const REWARD_ICON := Vector2(30, 30)
const REWARD_COLOR := Color(0.047, 0.047, 0.059, 0.6)
const COIN := preload("res://ui/hud/coin_big.png")
## Stands for a reward item the player hasn't been given yet
const HIDDEN_ITEM := "?"
const ISLAND_MAP := ^"../IslandMap"

@onready var _screen: Control = $Screen
@onready var _page: ColorRect = $Screen/Page
@onready var _column: Control = $Screen/Column
@onready var _picture: Control = $Screen/Column/View/Picture
@onready var _name: Label = $Screen/Column/View/Name
@onready var _seal: Control = $Screen/Column/View/Seal
@onready var _seal_ink: Control = $Screen/Column/View/Seal/Ink
@onready var _detail: Control = $Screen/Column/Detail
@onready var _objective: Label = $Screen/Column/Detail/Rows/Words/Objective
@onready var _reward: Control = $Screen/Column/Detail/Rows/Side/Reward
@onready var _reward_items: HBoxContainer = $Screen/Column/Detail/Rows/Side/Reward/Items
@onready var _status: Label = $Screen/Column/Detail/Rows/Words/Status
@onready var _track: Button = $Screen/Column/Detail/Rows/Side/Track
@onready var _description: Label = $Screen/Column/Detail/Rows/Words/Description
@onready var _below: Control = $Screen/Column/Below
@onready var _lists: Control = $Screen/Column/Below/Rows/Lists
@onready var _others: Control = $Screen/Column/Below/Rows/Lists/Others
@onready var _others_title: Label = $Screen/Column/Below/Rows/Lists/Others/Title
@onready var _card_scroll: ScrollContainer = $Screen/Column/Below/Rows/Lists/Others/Scroll
@onready var _cards: GridContainer = $Screen/Column/Below/Rows/Lists/Others/Scroll/Cards
@onready var _done: Control = $Screen/Column/Below/Rows/Lists/Done
@onready var _done_scroll: ScrollContainer = $Screen/Column/Below/Rows/Lists/Done/Scroll
@onready var _done_list: GridContainer = $Screen/Column/Below/Rows/Lists/Done/Scroll/List
@onready var _open_sound: AudioStreamPlayer = $OpenSound
@onready var _track_sound: AudioStreamPlayer = $TrackSound
@onready var _stamp_sound: AudioStreamPlayer = $StampSound

var _rows: Dictionary[StringName, Button] = {}
var _selected: StringName = &""
var _by_keys := false
var _lit_box := StyleBoxFlat.new()
var _mouse_mode_before: Input.MouseMode
var _open_tween: Tween
var _swap_tween: Tween
var _stamp_tween: Tween

func _ready() -> void:
	Missions.changed.connect(_redraw)
	Missions.tracked_changed.connect(_on_tracked_changed)
	_track.pressed.connect(_on_track_pressed)
	_seal_ink.set_instance_shader_parameter(&"wash", SEAL_COLOR)
	_seal_ink.set_instance_shader_parameter(&"line", 0.9)
	_seal_ink.set_instance_shader_parameter(&"box", _seal_ink.size)
	_seal_ink.draw.connect(_draw_box.bind(_seal_ink))
	_lit_box.bg_color = Color.WHITE
	_lit_box.content_margin_left = 18.0
	_lit_box.content_margin_right = 26.0
	_lit_box.content_margin_top = 0.0
	_lit_box.content_margin_bottom = 0.0
	visible = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("missions"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif visible:
		MenuFocus.on_input(event, get_viewport())
		_by_keys = not event is InputEventMouse

## First key press highlights the mission already shown
func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_viewport().gui_get_focus_owner() != null or not _rows.has(_selected):
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		(_track if _track.visible else _rows[_selected]).grab_focus()
		get_viewport().set_input_as_handled()

func open() -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	_selected = Missions.tracked()
	_redraw()
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	Dialogue.shade_hud(true)
	visible = true
	_play_open()
	_card_scroll.scroll_vertical = 0
	_done_scroll.scroll_vertical = 0

func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	visible = false
	Dialogue.shade_hud(false)
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().set_deferred(&"paused", false)

## The page burns open from its middle, as the island map does, while the words fade in
func _play_open() -> void:
	var paper := _page.material as ShaderMaterial
	paper.set_shader_parameter(&"open", 0.0)
	_column.modulate.a = 0.0
	_open_sound.play()
	_open_tween = MenuFocus.play_open(_open_tween, _screen, _column)
	_open_tween.tween_property(paper, ^"shader_parameter/open", 1.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_open_tween.tween_property(_column, ^"modulate:a", 1.0, WORDS_TIME).set_delay(WORDS_DELAY)

func _draw_box(ink: Control) -> void:
	ink.draw_rect(Rect2(Vector2.ZERO, ink.size).grow(StatBar.PAD), Color.WHITE)

func _redraw() -> void:
	for list: Control in [_cards, _done_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	_rows.clear()
	var active := Missions.active()
	var done := Missions.done()
	# Newest finished first, since that's the one the player just did
	done.reverse()
	for id in active.filter(_is_main) + active.filter(func(id: StringName) -> bool: return not _is_main(id)):
		var card: Card = CARD_SCENE.instantiate()
		_add_row(id, card, _cards)
		card.fill(id, _clouds())
		card.tracked = id == Missions.tracked()
	for id in done:
		var row: MissionRow = ROW_SCENE.instantiate()
		row.text = Missions.get_mission(id).title
		row.done = true
		row.custom_minimum_size.y = DONE_TALL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state: StringName in [&"hover", &"pressed", &"hover_pressed", &"focus"]:
			row.add_theme_stylebox_override(state, _lit_box)
		_add_row(id, row, _done_list)
	_done.visible = not done.is_empty()
	var keep := _selected if _rows.has(_selected) else &""
	if keep == &"" and not _rows.is_empty():
		keep = _rows.keys().front()
	_selected = &""
	_show_mission(keep, false)

func _is_main(id: StringName) -> bool:
	return not Missions.get_mission(id).optional

func _clouds() -> PackedVector4Array:
	var map := get_node_or_null(ISLAND_MAP)
	return map.veil() if map != null else PackedVector4Array()

func _add_row(id: StringName, row: Button, list: Control) -> void:
	row.pressed.connect(_on_row_pressed.bind(id))
	row.focus_entered.connect(_give_room.bind(row, list.get_parent()), CONNECT_DEFERRED)
	list.add_child(row)
	_rows[id] = row

func _give_room(row: Button, scroll: ScrollContainer) -> void:
	var seen := scroll.get_global_rect().grow_individual(0.0, -ROW_ROOM, 0.0, -ROW_ROOM)
	var at := row.get_global_rect()
	scroll.scroll_vertical += ceili(maxf(at.end.y - seen.end.y, 0.0)) - ceili(maxf(seen.position.y - at.position.y, 0.0))

func _on_row_pressed(id: StringName) -> void:
	_show_mission(id)
	if _by_keys and _track.visible:
		_track.grab_focus()

func _lay_out_cards() -> void:
	var cards: Array[Button] = []
	var main := false
	for id in _rows:
		var card := _rows[id] as Card
		if card == null:
			continue
		card.visible = id != _selected
		if card.visible:
			cards.append(card)
			main = main or _is_main(id)
	for card: Card in cards:
		card.shrink(cards.size() > LARGE_CARDS)
	_others.visible = not cards.is_empty()
	_others_title.text = "Other missions" if main else "Side missions"
	_done_list.columns = 1 if _others.visible else DONE_COLUMNS
	var tall := DONE_ROWS if _others.visible else mini(ceili(float(_done_list.get_child_count()) / DONE_COLUMNS), DONE_ROWS)
	_lists.custom_minimum_size.y = LIST_TITLE + DONE_TALL * tall
	_done.offset_transform_position.x = 0.0 if _others.visible else DONE_SHIFT
	_below.visible = _others.visible or _done.visible
	_join_focus(cards)

func _join_focus(cards: Array[Button]) -> void:
	var done: Array[Button] = []
	for row in _done_list.get_children():
		done.append(row)
	var first: Button = cards[0] if not cards.is_empty() else done[0] if not done.is_empty() else null
	var top: Button = _track if _track.visible else null
	_lead(_track, [null, null, null, first])
	_join_grid(cards, CARD_COLUMNS, top, null, done[0] if not done.is_empty() else null)
	_join_grid(done, _done_list.columns, top, cards[mini(cards.size(), CARD_COLUMNS) - 1] if not cards.is_empty() else null, null)

func _join_grid(grid: Array[Button], columns: int, top: Button, left: Button, right: Button) -> void:
	for i in grid.size():
		var column := i % columns
		_lead(grid[i], [
			grid[i - 1] if column > 0 else left,
			grid[i + 1] if column < columns - 1 and i + 1 < grid.size() else right,
			grid[i - columns] if i >= columns else top,
			grid[i + columns] if i + columns < grid.size() else null,
		])

func _lead(from: Button, to: Array) -> void:
	for side in 4:
		from.set_focus_neighbor([SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM][side], from.get_path_to(to[side]) if to[side] != null else ^".")

func _on_track_pressed() -> void:
	if _selected == Missions.tracked():
		Missions.untrack()
	else:
		Missions.track(_selected)

## Move the Tracking label, keeping the cards (and keyboard focus) as they are
func _on_tracked_changed() -> void:
	for id in _rows:
		if _rows[id] is Card:
			_rows[id].tracked = id == Missions.tracked()
	_fill_detail(_selected)
	if visible:
		_track_sound.pitch_scale = 1.0 if Missions.tracked() == _selected else UNTRACK_PITCH
		_track_sound.play()

func _show_mission(id: StringName, animate: bool = true) -> void:
	if id == _selected and id != &"":
		return
	if _rows.get(_selected) is MissionRow:
		_rows[_selected].selected = false
	_selected = id
	if _rows.get(id) is MissionRow:
		_rows[id].selected = true
	_fill_detail(id)
	_lay_out_cards()
	_play_stamp()
	if animate:
		_play_swap()

## Fade the new mission's details in, so switching reads as a change
func _play_swap() -> void:
	if _swap_tween:
		_swap_tween.kill()
	_swap_tween = create_tween().set_parallel()
	for part: Control in [_detail, _picture, _name]:
		part.modulate.a = 0.0
		_swap_tween.tween_property(part, ^"modulate:a", 1.0, SWAP_TIME)

## The seal comes down on a finished mission
func _play_stamp() -> void:
	if _stamp_tween:
		_stamp_tween.kill()
	if not _seal.visible or not visible:
		return
	_seal.scale = Vector2.ONE * STAMP_FROM
	_seal.modulate.a = 0.0
	_stamp_tween = create_tween().set_parallel()
	_stamp_tween.tween_property(_seal, ^"scale", Vector2.ONE, STAMP_TIME).set_delay(STAMP_DELAY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_stamp_tween.tween_property(_seal, ^"modulate:a", 1.0, STAMP_TIME * 0.6).set_delay(STAMP_DELAY)
	_stamp_tween.chain().tween_callback(_stamp_sound.play)

func _fill_detail(id: StringName) -> void:
	var mission := Missions.get_mission(id)
	_detail.visible = mission != null
	_picture.visible = mission != null
	_seal.visible = Missions.is_done(id)
	_reward.visible = mission != null and (mission.reward_money > 0 or mission.reward_item != &"")
	_track.visible = mission != null and not Missions.is_done(id)
	if mission == null:
		_status.text = ""
		_name.text = "No missions yet"
		return
	var finished := Missions.is_done(id)
	_name.text = mission.title
	_picture.show_place(id, _clouds())
	_fill_reward(mission, finished)
	_description.visible = not finished or mission.complete_text == ""
	_description.text = mission.description
	if finished:
		_objective.text = mission.complete_text
		_status.text = "Complete"
		return
	var reached := Missions.step_number(id)
	var is_tracked := id == Missions.tracked()
	_objective.text = Missions.step_text(id, reached)
	_status.text = "Step %d of %d   ·   %s" % [reached + 1, mission.steps.size(), "Tracking" if is_tracked else "In progress"]
	_track.text = "Untrack" if is_tracked else "Track"

func _fill_reward(mission: MissionData, finished: bool) -> void:
	for child in _reward_items.get_children():
		_reward_items.remove_child(child)
		child.queue_free()
	if mission.reward_money > 0:
		_add_reward(COIN, "%d Coins" % mission.reward_money)
	if mission.reward_item != &"":
		var item := Items.get_item(mission.reward_item)
		_add_reward(item.icon if finished else null, item.display_name if finished else "")

func _add_reward(icon: Texture2D, words: String) -> void:
	if icon == null:
		var slot := Control.new()
		slot.custom_minimum_size = REWARD_ICON
		slot.material = InventorySlot.LOOK
		slot.set_instance_shader_parameter(&"wash", REWARD_COLOR)
		slot.set_instance_shader_parameter(&"box", REWARD_ICON)
		slot.draw.connect(_draw_box.bind(slot))
		_reward_items.add_child(slot)
		var mark := Label.new()
		mark.text = HIDDEN_ITEM
		mark.theme_type_variation = &"MenuHeading"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = REWARD_ICON
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_reward_items.add_child(picture)
	var label := Label.new()
	label.text = words
	label.theme_type_variation = &"MenuLabel"
	_reward_items.add_child(label)
