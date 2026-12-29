## Quest finished, quest started or step done, shown over the running game. Leaves by itself
class_name QuestMoment
extends CanvasLayer

enum Kind { COMPLETE, NEW, STEP }

const STEP_SOUND := preload("res://assets/sfx/quest/step.wav")
const NEW_SOUND := preload("res://assets/sfx/quest/new.wav")
const COMPLETE_SOUND := preload("res://assets/sfx/quest/complete.wav")
const BIG_SOUND := preload("res://assets/sfx/quest/complete_big.wav")
const GLOW := preload("res://menu/gold_glow.gdshader")
const PAD := 64.0
const TOP := 42.0
const STEP_TOP := 150.0
const RISE := 14.0
const PICTURE := Vector2(60, 60)
const BIG_PICTURE := Vector2(66, 66)
const SMALL_PICTURE := Vector2(42, 42)
const LETTERS_PER_SECOND := 24.0
const WORDS_WIDE := 190.0
const BURN_TIME := 0.75

@onready var _column: Control = $Column
@onready var _stroke: Control = $Column/Stroke
@onready var _ink: ColorRect = $Column/Stroke/Ink
@onready var _clip: Control = $Column/Stroke/Clip
@onready var _title: Label = $Column/Stroke/Clip/Title
@onready var _panel: PanelContainer = $Column/Panel
@onready var _heading: Label = $Column/Panel/Row/Lines/Heading
@onready var _text: Label = $Column/Panel/Row/Lines/Text
@onready var _items: HBoxContainer = $Column/Panel/Row/Items
@onready var _note: Control = $Column/Panel/Row/Lines/Note
@onready var _note_label: Label = $Column/Panel/Row/Lines/Note/Label
@onready var _coin: TextureRect = $Column/Panel/Row/Lines/Note/Coin
@onready var _news: Label = $Column/Panel/Row/Lines/News
@onready var _embers: CPUParticles2D = $Column/Stroke/Embers
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _item_sound: AudioStreamPlayer = $ItemSound

var _tween: Tween
var _coins_due := false
var _shades := false

func _ready() -> void:
	hide()

func is_showing() -> bool:
	return _tween != null

func is_step() -> bool:
	return _tween != null and not _shades

## Mission coins wait for the moment to send them flying
func holds_coins() -> bool:
	return _coins_due

## A menu, a talk, a film or death covers the game, so the moment waits
func is_held() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return get_tree().paused or Dialogue.active or not Missions.is_processing() or player == null or not player.is_alive() or not player.camera.current

func play(popup: Dictionary) -> void:
	stop()
	var kind: Kind = popup["moment"]
	var big: bool = popup.get("big", false)
	var small := kind != Kind.COMPLETE
	var box := Vector2(520, 70) if big else Vector2(410, 54)
	var letters := 38 if big else 29
	if small:
		letters = 19 if kind == Kind.NEW else 18
		_title.add_theme_font_size_override(&"font_size", letters)
		var words := _title.get_theme_font(&"font").get_string_size(popup["speaker"], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		box = Vector2(maxf(words + 90.0, 200.0), 38.0)
	_title.add_theme_font_size_override(&"font_size", letters)
	_title.text = popup["speaker"]
	_stroke.custom_minimum_size = box
	_ink.position = Vector2(-PAD, -PAD)
	_ink.size = box + Vector2(PAD, PAD) * 2.0
	_clip.size = Vector2(0, box.y)
	_title.size = box
	_title.modulate.a = 1.0
	_set_ink(box, &"box")
	for part: StringName in [&"sweep", &"fire", &"burn"]:
		_set_ink(0.0, part)
	_fill_panel(popup, kind, big)
	_column.offset_top = STEP_TOP if kind == Kind.STEP else TOP
	_column.reset_size()
	var wide := _column.size.x
	_column.offset_left = -wide / 2.0
	_column.offset_right = wide / 2.0
	_stroke.pivot_offset = box / 2.0
	_stroke.scale = Vector2.ONE
	_embers.position = Vector2(box.x / 2.0, box.y * 0.2)
	_embers.emission_rect_extents = Vector2(box.x * 0.46, 4.0)
	_embers.emitting = false
	_coins_due = popup.get("coins", 0) > 0
	_shades = kind != Kind.STEP
	_sound.stream = popup.get("sound")
	if _sound.stream == null:
		_sound.stream = [COMPLETE_SOUND, NEW_SOUND, STEP_SOUND][kind] if not big else BIG_SOUND
	_sound.play()
	_run(popup, kind, big, box)
	_process(0.0)

func stop() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	_coins_due = false
	_embers.emitting = false
	hide()
	if _shades and not Dialogue.active:
		Dialogue.shade_hud(false)
	_shades = false

func _process(_delta: float) -> void:
	if _tween == null:
		return
	var held := is_held()
	visible = not held
	if held:
		_tween.pause()
	else:
		_tween.play()
	if _shades and not held:
		Dialogue.shade_hud(true)

func _run(popup: Dictionary, kind: Kind, big: bool, box: Vector2) -> void:
	var sweep := 0.42 if big else 0.3
	var land := 0.3 if big else 0.22
	_tween = create_tween().set_parallel()
	_tween.tween_method(_set_ink.bind(&"sweep"), 0.0, 1.0, sweep).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_clip, ^"size:x", box.x, sweep).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.05)
	_tween.tween_method(_set_ink.bind(&"fire"), 0.0, 1.0, 0.35).set_delay(land)
	if kind == Kind.COMPLETE:
		_tween.tween_property(_stroke, ^"scale", Vector2.ONE * (1.09 if big else 1.05), 0.07).set_delay(land)
		_tween.tween_property(_stroke, ^"scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(land + 0.07)
	if big:
		_tween.tween_callback(_embers.restart).set_delay(land)
	var ready_at := sweep + 0.15
	if _panel.visible:
		_panel.modulate.a = 0.0
		_panel.offset_transform_position = Vector2(0, -RISE)
		_tween.tween_property(_panel, ^"modulate:a", 1.0, 0.25).set_delay(sweep)
		_tween.tween_property(_panel, ^"offset_transform_position", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(sweep)
	for cell: Control in _items.get_children():
		var picture := cell.get_child(0) as Control
		ready_at += 0.22
		cell.modulate.a = 0.0
		picture.offset_transform_scale = Vector2.ONE * 0.3
		_tween.tween_property(cell, ^"modulate:a", 1.0, 0.15).set_delay(ready_at)
		_tween.tween_property(picture, ^"offset_transform_scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(ready_at)
	if _items.get_child_count() > 0:
		_tween.tween_callback(_item_sound.play).set_delay(sweep + 0.37)
	if _coins_due:
		_tween.tween_callback(_send_coins.bind(popup["coins"])).set_delay(ready_at + 0.55)
	var shortest := 1.6 if kind == Kind.STEP else 2.2 if kind == Kind.NEW else 3.2 if big else 2.4
	var words: String = popup["speaker"] if kind == Kind.STEP else popup["text"] + popup.get("news", "")
	var leave := ready_at + maxf(shortest, words.length() / LETTERS_PER_SECOND)
	_tween.tween_method(_set_ink.bind(&"burn"), 0.0, 1.0, BURN_TIME).set_delay(leave)
	_tween.tween_property(_title, ^"modulate:a", 0.0, BURN_TIME * 0.55).set_delay(leave)
	_tween.tween_property(_panel, ^"modulate:a", 0.0, BURN_TIME * 0.5).set_delay(leave)
	_tween.chain().tween_callback(stop)

func _fill_panel(popup: Dictionary, kind: Kind, big: bool) -> void:
	_panel.visible = kind != Kind.STEP
	_panel.custom_minimum_size.x = 440.0 if kind == Kind.COMPLETE else 330.0
	_heading.add_theme_font_size_override(&"font_size", 17 if kind == Kind.NEW else 20)
	_heading.text = popup.get("heading", "")
	_text.text = popup["text"]
	_text.visible = _text.text != ""
	_note_label.text = popup.get("note", "")
	_note.visible = _note_label.text != ""
	_coin.visible = popup.get("coins", 0) > 0
	_news.text = popup.get("news", "").replace("   \u00b7   ", "\n")
	_news.visible = _news.text != ""
	for cell in _items.get_children():
		_items.remove_child(cell)
		cell.queue_free()
	var items: Array = popup.get("items", [])
	_items.visible = not items.is_empty()
	_heading.custom_minimum_size.x = WORDS_WIDE if _items.visible else 0.0
	for item: ItemData in items:
		_items.add_child(_make_cell(item, BIG_PICTURE if big else SMALL_PICTURE if kind == Kind.NEW else PICTURE))

func _make_cell(item: ItemData, picture_size: Vector2) -> Control:
	var cell := VBoxContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = item.icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.custom_minimum_size = picture_size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.offset_transform_enabled = true
	picture.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	cell.add_child(picture)
	var glow := ColorRect.new()
	glow.material = ShaderMaterial.new()
	(glow.material as ShaderMaterial).shader = GLOW
	glow.show_behind_parent = true
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(glow)
	glow.position = -picture_size * 0.5
	glow.size = picture_size * 2.0
	var words := Label.new()
	words.text = item.display_name
	words.theme_type_variation = &"MenuLabel"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(words)
	return cell

func _send_coins(coins: int) -> void:
	_coins_due = false
	for hud in get_tree().get_nodes_in_group(&"hud"):
		hud.get_node(^"Coins").fly_in(_coin.get_global_rect().get_center(), coins)

func _set_ink(value: Variant, part: StringName) -> void:
	(_ink.material as ShaderMaterial).set_shader_parameter(part, value)
