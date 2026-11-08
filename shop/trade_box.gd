class_name TradeBox
extends Control

signal answered(amount: int)

const SHOP_THEME := preload("res://shop/shop_theme.tres")
const COIN := preload("res://shop/coin.svg")
const COIN_COLOR := Color(0.898, 0.376, 0.29)
const WIDTH := 300
const BUTTON_HEIGHT := 40
const HOLD_DELAY := 0.4
const HOLD_STEP := 0.06
const AT_LIMIT_ALPHA := 0.35

var _over: Control
var _area := CenterContainer.new()
var _icon := TextureRect.new()
var _name := Label.new()
var _tag := Label.new()
var _count := Label.new()
var _have := Label.new()
var _total := Label.new()
var _less: Button
var _more: Button
var _max: Button
var _no: Button
var _yes: Button
var _price := 0
var _most := 1
var _amount := 1
var _hold_step := 0
var _hold_time := 0.0

func _ready() -> void:
	theme = SHOP_THEME
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_area.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_area)
	var box := PanelContainer.new()
	box.theme_type_variation = &"ShopSwitch"
	box.custom_minimum_size.x = WIDTH
	_area.add_child(box)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	box.add_child(margin)
	var column := _row(VBoxContainer.new(), 16)
	margin.add_child(column)
	var head := _row(HBoxContainer.new(), 10)
	_icon.custom_minimum_size = Vector2(30, 30)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	head.add_child(_icon)
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_name)
	_tag.theme_type_variation = &"ShopTag"
	_tag.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_tag)
	column.add_child(head)
	var amount := _row(HBoxContainer.new(), 8)
	amount.alignment = BoxContainer.ALIGNMENT_CENTER
	_less = _step_button("−", -1)
	amount.add_child(_less)
	_count.theme_type_variation = &"ShopBalance"
	_count.custom_minimum_size.x = 64
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.add_child(_count)
	_more = _step_button("+", 1)
	amount.add_child(_more)
	_max = _word_button("MAX")
	_max.custom_minimum_size.x = 64
	_max.pressed.connect(func() -> void: _set_amount(_most))
	amount.add_child(_max)
	column.add_child(amount)
	var info := _row(HBoxContainer.new(), 6)
	_have.theme_type_variation = &"ShopMeta"
	_have.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_child(_have)
	var coin := TextureRect.new()
	coin.texture = COIN
	coin.modulate = COIN_COLOR
	coin.custom_minimum_size = Vector2(14, 14)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	info.add_child(coin)
	_total.theme_type_variation = &"ShopPrice"
	info.add_child(_total)
	column.add_child(info)
	var answer := _row(HBoxContainer.new(), 8)
	_no = _word_button("NO")
	_no.size_flags_horizontal = SIZE_EXPAND_FILL
	_no.pressed.connect(_answer.bind(0))
	answer.add_child(_no)
	_yes = _word_button("YES")
	_yes.size_flags_horizontal = SIZE_EXPAND_FILL
	_yes.pressed.connect(func() -> void: _answer(_amount))
	_paint_yes()
	answer.add_child(_yes)
	column.add_child(answer)
	_link_focus()
	visible = false

func follow(target: Control) -> void:
	_over = target
	_over.item_rect_changed.connect(_fit)
	_fit()

func ask(item: ItemData, buying: bool, price: int, have: int, most: int) -> void:
	_price = price
	_most = maxi(most, 1)
	_icon.texture = item.icon
	_icon.visible = item.icon != null
	_name.text = item.display_name
	_tag.text = "BUY" if buying else "SELL"
	_have.text = "You have %d" % have
	_set_amount(1)
	_fit()
	show()
	_no.grab_focus()

func close() -> void:
	_hold_step = 0
	hide()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_answer(0)
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_viewport().gui_get_focus_owner() != null:
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		_no.grab_focus()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _hold_step == 0:
		return
	_hold_time += delta
	while _hold_time >= HOLD_DELAY:
		_hold_time -= HOLD_STEP
		_set_amount(_amount + _hold_step)

func _answer(amount: int) -> void:
	close()
	answered.emit(amount)

func _set_amount(amount: int) -> void:
	_amount = clampi(amount, 1, _most)
	_count.text = str(_amount)
	_total.text = str(_amount * _price)
	_less.modulate.a = AT_LIMIT_ALPHA if _amount == 1 else 1.0
	_more.modulate.a = AT_LIMIT_ALPHA if _amount == _most else 1.0
	_max.modulate.a = AT_LIMIT_ALPHA if _amount == _most else 1.0

func _start_hold(step: int) -> void:
	_hold_step = step
	_hold_time = 0.0
	_set_amount(_amount + step)

func _stop_hold() -> void:
	_hold_step = 0

func _fit() -> void:
	if _over == null:
		return
	_area.global_position = _over.global_position
	_area.size = _over.size

func _row(box: BoxContainer, gap: int) -> BoxContainer:
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	return box

func _step_button(text: String, step: int) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"ShopRow"
	button.text = text
	button.custom_minimum_size = Vector2(BUTTON_HEIGHT, BUTTON_HEIGHT)
	button.add_theme_font_size_override("font_size", 20)
	button.button_down.connect(_start_hold.bind(step))
	button.button_up.connect(_stop_hold)
	return button

func _word_button(text: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"ShopRow"
	button.text = text
	button.custom_minimum_size.y = BUTTON_HEIGHT
	button.add_theme_font_override("font", SHOP_THEME.get_font(&"font", &"ShopTab"))
	button.add_theme_font_size_override("font_size", 13)
	return button

func _paint_yes() -> void:
	var red := SHOP_THEME.get_stylebox(&"pressed", &"ShopTab") as StyleBoxFlat
	var lit := red.duplicate() as StyleBoxFlat
	lit.bg_color = red.bg_color.lightened(0.15)
	for state in ["normal", "pressed"]:
		_yes.add_theme_stylebox_override(state, red)
	for state in ["hover", "hover_pressed"]:
		_yes.add_theme_stylebox_override(state, lit)
	_yes.add_theme_stylebox_override("focus", SHOP_THEME.get_stylebox(&"focus", &"ShopTab"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_yes.add_theme_color_override(state, Color.WHITE)

func _link_focus() -> void:
	var grid: Array[Array] = [[_less, _more, _max], [_no, _yes]]
	var order: Array[Button] = [_less, _more, _max, _no, _yes]
	for r in grid.size():
		var line: Array = grid[r]
		var other: Array = grid[1 - r]
		for c in line.size():
			var button: Button = line[c]
			var across: Button = other[mini(c, other.size() - 1)]
			button.focus_neighbor_left = button.get_path_to(line[maxi(c - 1, 0)])
			button.focus_neighbor_right = button.get_path_to(line[mini(c + 1, line.size() - 1)])
			button.focus_neighbor_top = button.get_path_to(button if r == 0 else across)
			button.focus_neighbor_bottom = button.get_path_to(across if r == 0 else button)
	for i in order.size():
		order[i].focus_next = order[i].get_path_to(order[(i + 1) % order.size()])
		order[i].focus_previous = order[i].get_path_to(order[i - 1])
