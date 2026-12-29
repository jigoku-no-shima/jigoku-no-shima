extends VBoxContainer

const SHORT_ALPHA := 0.4
const TITLE_HEIGHT := 28
const NAME_SIZE := 24
const NAME_ROOM := 240.0
const STAGE_WASH := Color(0.047, 0.047, 0.059, 0.72)
const NUMBER_SIZE := 18

@onready var _stage_ink: Control = $Stage/Ink
@onready var _picture: TextureRect = $Stage/Picture
@onready var _kind: Label = $Kind
@onready var _name: Label = $Name
@onready var _stats: VBoxContainer = $Stats
@onready var _description: Label = $Description
@onready var _have: Label = $Foot/Have
@onready var _need: Label = $Foot/Need
@onready var _coin: TextureRect = $Foot/Coin
@onready var _price: Label = $Foot/Price
@onready var _coin_color := _coin.self_modulate


func _ready() -> void:
	_stage_ink.set_instance_shader_parameter(&"wash", STAGE_WASH)
	_stage_ink.set_instance_shader_parameter(&"line", 0.8)
	_stage_ink.draw.connect(_draw_stage)


func _draw_stage() -> void:
	_stage_ink.set_instance_shader_parameter(&"box", _stage_ink.size)
	_stage_ink.draw_rect(Rect2(Vector2.ZERO, _stage_ink.size).grow(StatBar.PAD), Color.WHITE)


## Long names shrink to stay on one stroke
func _fit_name() -> void:
	var font := _name.get_theme_font(&"font")
	var letters := NAME_SIZE
	while letters > 14 and font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > NAME_ROOM:
		letters -= 1
	_name.add_theme_font_size_override(&"font_size", letters)


func show_item(item: ItemData, price: int, need: int, closed_text: String) -> void:
	_picture.texture = item.icon
	_kind.text = ItemInfo.kind(item)
	_kind.visible = _kind.text != ""
	_name.text = item.display_name
	_fit_name()
	_description.text = item.description
	_fill_stats(item)
	_have.text = "You have %d" % Inventory.count(item.id)
	_need.text = "Need %d more" % need
	_need.visible = need > 0
	_coin.visible = closed_text == ""
	_coin.self_modulate = Color(1, 1, 1, SHORT_ALPHA) if need > 0 else _coin_color
	_price.text = closed_text if closed_text != "" else str(price)
	_price.modulate.a = SHORT_ALPHA if need > 0 or closed_text != "" else 1.0


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for row in _stats.get_children():
		if row is Label:
			out.append((row as Label).text)
		else:
			out.append(" ".join(row.get_children().map(func(part: Label) -> String: return part.text)))
	return out


func _fill_stats(item: ItemData) -> void:
	for child in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()
	for bonus: Array in ItemInfo.bonuses(item):
		_add_stat(bonus[0], bonus[1], Color.WHITE, bonus.size() < 3)
	var change := ItemInfo.change(item, get_tree().get_first_node_in_group(&"player") as Player)
	if not change.is_empty():
		var title := Label.new()
		title.theme_type_variation = &"MenuSection"
		title.uppercase = true
		title.text = change["title"]
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		title.custom_minimum_size.y = TITLE_HEIGHT
		_stats.add_child(title)
		for row: Array in change["rows"]:
			_add_stat(row[0], row[1], row[2])
	_stats.visible = _stats.get_child_count() > 0


func _add_stat(value: String, stat: String, color: Color, value_first := true) -> void:
	var row := HBoxContainer.new()
	var number := Label.new()
	number.text = value
	number.add_theme_color_override(&"font_color", color)
	number.theme_type_variation = &"ShopBalance"
	number.add_theme_font_size_override(&"font_size", NUMBER_SIZE)
	var word := Label.new()
	word.text = stat
	word.theme_type_variation = &"MenuLabel"
	for part: Label in ([number, word] if value_first else [word, number]):
		row.add_child(part)
	_stats.add_child(row)
