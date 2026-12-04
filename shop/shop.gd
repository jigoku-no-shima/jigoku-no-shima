## Merchant's screen over game: buy from its stock, sell from bag
extends CanvasLayer

signal closed

const COIN := preload("res://shop/coin.svg")
const COIN_COLOR := Color(0.898, 0.376, 0.29)
## Hand slots that get IN HAND tag. Head is worn, not held
const HANDS: Array[StringName] = [&"right_hand", &"left_hand", &"both_hands"]
const ROW_HEIGHT := 48
const ROW_PADDING := 14
const COIN_SIZE := 14
const ICON_SIZE := 30
## Widest name before it trims to "…"
const NAME_MAX_WIDTH := 170
## Rows shown at once at 648 px base height. Longer lists scroll
const VISIBLE_ROWS := 9
## Seconds money change or message stays before fading
const NOTE_TIME := 1.6
const FADE_TIME := 0.5
## Text opacity on sold out and not buying rows
const CLOSED_ALPHA := 0.3
## Text opacity on sell rows player has none of
const NONE_HELD_ALPHA := 0.55
## Price opacity when player can't afford it
const SHORT_ALPHA := 0.4
const MOST_PER_TRADE := 99

## Played when the player can't afford an item
@export var deny_sound: AudioStream = preload("res://assets/sfx/ui/deny3.wav")
@export var deny_volume_db: float = 0.0

@onready var _switch: Control = $Screen/Panel/VBox/Header/Bar/Switch
@onready var _buy_tab: Button = $Screen/Panel/VBox/Header/Bar/Switch/Tabs/Buy
@onready var _sell_tab: Button = $Screen/Panel/VBox/Header/Bar/Switch/Tabs/Sell
@onready var _balance: Label = $Screen/Panel/VBox/Header/Bar/Chip/Balance/Money/Amount
@onready var _change: Label = $Screen/Panel/VBox/Header/Bar/Chip/Balance/Change
@onready var _scroll: ScrollContainer = $Screen/Panel/VBox/Body/Scroll
@onready var _list: VBoxContainer = $Screen/Panel/VBox/Body/Scroll/List
@onready var _message: Label = $Screen/Panel/VBox/Note/Message
@onready var _title: Label = $Screen/NameCard/Name
@onready var _panel: Control = $Screen/Panel

var _player: Player
var _stock: ShopStock
# Rows to buy from, then rows to sell to. Each has item, price, limit
var _for_sale: Array[Dictionary] = []
var _wanted: Array[Dictionary] = []
# Every row this merchant buys. _wanted may be just the ones the player has
var _all_wanted: Array[Dictionary] = []
# Buy side shown, else sell side
var _buying := true
var _rows: Array[Button] = []
# Copies of limited entries traded so far, by stock id then item id
var _sold: Dictionary = {}
var _bought: Dictionary = {}
var _mouse_mode_before: Input.MouseMode
var _camera_before: Camera3D
var _balance_shown := 0
# Money change shown beside balance, summed until it fades
var _change_total := 0
var _change_tween: Tween
var _message_tween: Tween
# Copies just bought from each row, summed until its +N fades
var _gains: Array[int] = []
var _gain_tweens: Array[Tween] = []
var _info := ItemInfo.new()
var _hovered_row: Button
var _trade_box := TradeBox.new()
var _asked_row := -1
var _asked_with_focus := false
var _deny_audio: AudioStreamPlayer

func _ready() -> void:
	_deny_audio = AudioStreamPlayer.new()
	_deny_audio.bus = &"SFX"
	add_child(_deny_audio)
	$Screen.add_child(_info)
	$Screen.add_child(_trade_box)
	_trade_box.follow(_panel)
	_trade_box.answered.connect(_on_answered)
	_scroll.get_v_scroll_bar().value_changed.connect(_show_info.unbind(1))
	_buy_tab.pressed.connect(_on_tab_pressed.bind(true))
	_sell_tab.pressed.connect(_on_tab_pressed.bind(false))
	Inventory.changed.connect(_refresh)
	Money.balance_changed.connect(_on_balance_changed)
	Save.register("shop", self)
	visible = false

## Close on Escape or B. Drop highlight on mouse move
func _input(event: InputEvent) -> void:
	if not visible or _trade_box.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

## Highlight first open row on first key or button press
func _unhandled_input(event: InputEvent) -> void:
	if not visible or _trade_box.visible or get_viewport().gui_get_focus_owner() != null:
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		_focus_near(0)
		get_viewport().set_input_as_handled()

## Show stock, freeze game, use camera if given. Nothing if paused or talking
func open(stock: ShopStock, title: String, camera: Camera3D = null) -> void:
	if visible or Dialogue.active or get_tree().paused:
		return
	if stock == null or stock.id == &"":
		push_error("Shop.open: needs a stock with an id")
		return
	var for_sale := stock.sell_rows()
	var wanted := stock.buy_rows()
	if for_sale.is_empty() and wanted.is_empty():
		push_error("Shop.open: %s has nothing to trade" % stock.id)
		return
	_stock = stock
	_for_sale = for_sale
	_all_wanted = wanted
	_wanted = _sellable_now()
	_player = get_tree().get_first_node_in_group("player") as Player
	_title.text = title
	_switch.visible = not for_sale.is_empty() and not wanted.is_empty()
	_balance_shown = Money.balance
	_balance.text = str(_balance_shown)
	_hide_notes()
	_camera_before = null
	if camera != null:
		_camera_before = get_viewport().get_camera_3d()
		camera.current = true
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	visible = true
	_show_side(not for_sale.is_empty())

## Hide shop, give camera and mouse back, then unfreeze game
func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	_hovered_row = null
	_info.hide()
	_trade_box.close()
	visible = false
	if is_instance_valid(_camera_before):
		_camera_before.current = true
	_camera_before = null
	Input.set_mouse_mode(_mouse_mode_before)
	# Unpause after this frame's input. Escape is also player's quit key
	get_tree().set_deferred(&"paused", false)
	closed.emit()

func save_state() -> Dictionary:
	return {"sold": _counts_to_save(_sold), "bought": _counts_to_save(_bought)}

## Restore counts, keeping unseen stocks and items. {} clears both
func load_state(data: Dictionary) -> void:
	_sold = _counts_from_save(data.get("sold", {}), "sold")
	_bought = _counts_from_save(data.get("bought", {}), "bought")
	_refresh()

## Switch side unless already on it
func _on_tab_pressed(buying: bool) -> void:
	if buying != _buying:
		_show_side(buying)

## Rebuild list for side, then draw it
func _show_side(buying: bool) -> void:
	_buying = buying
	_buy_tab.set_pressed_no_signal(buying)
	_sell_tab.set_pressed_no_signal(not buying)
	_hovered_row = null
	for row in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	for tween in _gain_tweens:
		if tween != null:
			tween.kill()
	_gain_tweens.clear()
	_gains.clear()
	for i in _entries().size():
		_rows.append(_add_row(i))
		_gains.append(0)
		_gain_tweens.append(null)
	_fit_scroll()
	_refresh()

## Grow list with its rows up to VISIBLE_ROWS, then scroll. Back to top
func _fit_scroll() -> void:
	var shown := mini(_rows.size(), VISIBLE_ROWS)
	var gaps := maxi(shown - 1, 0) * _list.get_theme_constant(&"separation")
	_scroll.custom_minimum_size.y = maxf(_list.custom_minimum_size.y, shown * ROW_HEIGHT + gaps)
	_scroll.scroll_vertical = 0

## Rows the Sell tab shows: all of them, or only items held if the stock asks for that
func _sellable_now() -> Array[Dictionary]:
	if _stock == null or not _stock.sell_list_held_only:
		return _all_wanted.duplicate()
	var held: Array[Dictionary] = []
	for entry in _all_wanted:
		if Inventory.count((entry["item"] as ItemData).id) > 0:
			held.append(entry)
	return held

func _items_of(entries: Array[Dictionary]) -> Array:
	return entries.map(func(entry: Dictionary) -> StringName: return (entry["item"] as ItemData).id)

## Get entries on shown side
func _entries() -> Array[Dictionary]:
	return _for_sale if _buying else _wanted

## Build row i: name and notes on left, coin and price on right
func _add_row(i: int) -> Button:
	var row := Button.new()
	row.theme_type_variation = &"ShopRow"
	row.custom_minimum_size.y = ROW_HEIGHT
	row.pressed.connect(_ask_trade.bind(i))
	row.mouse_entered.connect(_on_row_hovered.bind(row, true))
	row.mouse_exited.connect(_on_row_hovered.bind(row, false))
	row.focus_entered.connect(_show_info)
	row.focus_exited.connect(_show_info)
	var line := _box(12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = ROW_PADDING
	line.offset_right = -ROW_PADDING
	row.add_child(line)
	var who := _box(10)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(who)
	var icon := _picture("Icon", null, ICON_SIZE)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	who.add_child(icon)
	var name_label := _new_label("Name", &"")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(name_label)
	who.add_child(_new_label("Meta", &"ShopMeta"))
	var gain := _new_label("Gain", &"ShopChange")
	gain.modulate.a = 0.0
	who.add_child(gain)
	var tag := _new_label("Tag", &"ShopTag")
	tag.text = "IN HAND"
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(tag)
	var price := _box(6)
	line.add_child(price)
	price.add_child(_picture("Coin", COIN, COIN_SIZE))
	price.add_child(_new_label("Amount", &"ShopPrice"))
	_list.add_child(row)
	return row

func _picture(part: String, texture: Texture2D, px: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = part
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(px, px)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

## Make box with parts gap px apart, letting mouse through
func _box(gap: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

## Make row label in theme style, centered on line
func _new_label(part: String, style: StringName) -> Label:
	var label := Label.new()
	label.name = part
	label.theme_type_variation = style
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

## Redraw every row from counts, bag, and money. Nothing if hidden
func _refresh() -> void:
	if not visible:
		return
	# Items came or went, so the held-only sell list needs new rows
	var sellable := _sellable_now()
	if _items_of(sellable) != _items_of(_wanted):
		_wanted = sellable
		if not _buying:
			_show_side(false)
			return
	var hands := _in_hand()
	var entries := _entries()
	for i in _rows.size():
		if _buying:
			_draw_buy_row(_rows[i], entries[i])
		else:
			_draw_sell_row(_rows[i], entries[i], hands)
	_show_info()

func _on_row_hovered(row: Button, inside: bool) -> void:
	if inside:
		_hovered_row = row
	elif _hovered_row == row:
		_hovered_row = null
	_show_info()

func _show_info() -> void:
	var row := get_viewport().gui_get_focus_owner() as Button
	if row not in _rows:
		row = _hovered_row
	var i := _rows.find(row)
	if not visible or i == -1 or not row.is_inside_tree():
		_info.hide()
		return
	var panel := _panel.get_global_rect()
	var at := row.get_global_rect()
	_info.show_item(_entries()[i]["item"], Rect2(panel.position.x, at.position.y, panel.size.x, at.size.y))

## Draw buy row: copies left, dim price if short. SOLD OUT once gone, OWNED for gear the player has
func _draw_buy_row(row: Button, entry: Dictionary) -> void:
	var left := _left(_sold, entry)
	var one_time := _is_one_time(entry["item"])
	var meta := _label_of(row, "Meta")
	meta.text = "%d left" % left
	meta.visible = left > 0 and not one_time
	_label_of(row, "Tag").visible = false
	_draw_name_and_price(row, entry, left == 0, "OWNED" if one_time else "SOLD OUT")
	if left != 0 and not Money.can_afford(entry["price"]):
		_label_of(row, "Amount").modulate.a = SHORT_ALPHA
		_coin_of(row).modulate = Color(1, 1, 1, SHORT_ALPHA)

## Draw sell row: count and IN HAND, dim if none. NOT BUYING at limit
func _draw_sell_row(row: Button, entry: Dictionary, hands: Dictionary) -> void:
	var item: ItemData = entry["item"]
	var out := _left(_bought, entry) == 0
	var held := Inventory.count(item.id)
	var meta := _label_of(row, "Meta")
	meta.text = "×%d" % held
	meta.visible = not out
	_label_of(row, "Tag").visible = not out and held > 0 and hands.has(item.id)
	_draw_name_and_price(row, entry, out, "NOT BUYING")
	if not out and held == 0:
		_label_of(row, "Name").modulate.a = NONE_HELD_ALPHA
		_label_of(row, "Amount").modulate.a = NONE_HELD_ALPHA
		_icon_of(row).modulate.a = NONE_HELD_ALPHA

## Draw icon, name and price, or grey out closed row and skip it on keys
func _draw_name_and_price(row: Button, entry: Dictionary, out: bool, closed_text: String) -> void:
	var item: ItemData = entry["item"]
	var name_label := _label_of(row, "Name")
	var amount := _label_of(row, "Amount")
	var icon := _icon_of(row)
	icon.texture = item.icon
	icon.visible = item.icon != null
	icon.modulate.a = CLOSED_ALPHA if out else 1.0
	name_label.text = item.display_name
	# Trimming drops label's natural width, so set it by hand
	var font := name_label.get_theme_font(&"font")
	var width := font.get_string_size(item.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_label.get_theme_font_size(&"font_size")).x
	name_label.custom_minimum_size.x = minf(ceilf(width), NAME_MAX_WIDTH)
	amount.text = closed_text if out else str(entry["price"])
	amount.theme_type_variation = &"ShopClosedPrice" if out else &"ShopPrice"
	name_label.modulate.a = CLOSED_ALPHA if out else 1.0
	amount.modulate.a = CLOSED_ALPHA if out else 1.0
	var coin := _coin_of(row)
	coin.visible = not out
	coin.modulate = COIN_COLOR
	MenuFocus.set_enabled(row, not out)

## Find row's label by name
func _label_of(row: Button, part: String) -> Label:
	return row.find_child(part, true, false) as Label

## Find row's coin
func _coin_of(row: Button) -> TextureRect:
	return row.find_child("Coin", true, false) as TextureRect

func _icon_of(row: Button) -> TextureRect:
	return row.find_child("Icon", true, false) as TextureRect

func _ask_trade(i: int) -> void:
	var entry := _entries()[i]
	if not (_can_buy(entry) if _buying else _can_sell(entry)):
		return
	_asked_row = i
	_asked_with_focus = _rows[i].has_focus()
	var item: ItemData = entry["item"]
	var most := _most_to_buy(entry) if _buying else _most_to_sell(entry)
	_info.hide()
	_trade_box.ask(item, _buying, entry["price"], Inventory.count(item.id), most)

func _on_answered(amount: int) -> void:
	if amount > 0:
		_trade(_asked_row, amount)
	if _asked_with_focus:
		_focus_near(_asked_row)
	_show_info()

func _most_to_buy(entry: Dictionary) -> int:
	var item: ItemData = entry["item"]
	var price: int = entry["price"]
	var most := _left(_sold, entry)
	if most == -1:
		most = MOST_PER_TRADE
	if price > 0:
		most = mini(most, floori(Money.balance / float(price)))
	while most > 1 and not Inventory.can_add(item.id, most):
		most -= 1
	return most

func _most_to_sell(entry: Dictionary) -> int:
	var held := Inventory.count((entry["item"] as ItemData).id)
	var left := _left(_bought, entry)
	return held if left == -1 else mini(held, left)

## Buy or sell amount of row i's item
func _trade(i: int, amount: int) -> void:
	if _buying:
		if _buy(_for_sale[i], amount):
			_show_gain(i, amount)
	else:
		_sell(_wanted[i], amount)
	_refresh()

## Take money then give amount. False if sold out, short, or bag full
func _buy(entry: Dictionary, amount: int) -> bool:
	var item: ItemData = entry["item"]
	var cost: int = entry["price"] * amount
	if not _can_buy(entry, amount):
		return false
	if not Money.spend(cost):
		return false
	if not Inventory.add(item.id, amount):
		# Now, so the refund shows straight away beside the purchase it undoes
		Money.add(cost, true)
		push_error("Shop: could not add %s after taking the money, refunded" % item.id)
		return false
	if entry["limit"] > 0 and not _is_one_time(item):
		_count(_sold, item.id, amount)
	return true

func _can_buy(entry: Dictionary, amount := 1) -> bool:
	var left := _left(_sold, entry)
	if left == 0 or (left != -1 and left < amount):
		return false
	if not Money.can_afford(entry["price"] * amount):
		_say("Not enough money")
		_play_deny()
		return false
	if not Inventory.can_add((entry["item"] as ItemData).id, amount):
		_say("Bag full")
		return false
	return true

## Add amount to row i's +N, then show it and fade it
func _show_gain(i: int, amount: int) -> void:
	_gains[i] += amount
	var gain := _label_of(_rows[i], "Gain")
	gain.text = "+%d" % _gains[i]
	_gain_tweens[i] = _flash(gain, _gain_tweens[i])
	_gain_tweens[i].finished.connect(func() -> void: _gains[i] = 0)

## Take amount from bag then pay for them. Nothing if not buying or too few held
func _sell(entry: Dictionary, amount: int) -> void:
	var item: ItemData = entry["item"]
	if not _can_sell(entry, amount):
		return
	if not Inventory.remove(item.id, amount):
		return
	# Now, so the HUD's coin drop and its sound play while the shop is open
	Money.add(entry["price"] * amount, true)
	if entry["limit"] > 0:
		_count(_bought, item.id, amount)

func _can_sell(entry: Dictionary, amount := 1) -> bool:
	var left := _left(_bought, entry)
	if left == 0 or (left != -1 and left < amount):
		return false
	if not Inventory.has((entry["item"] as ItemData).id, amount):
		_say("None to sell")
		return false
	return true

## Count copies left before entry's limit. -1 if unlimited.
## Gear (weapons and armor) sells one copy, and none while the player already has it
func _left(counts: Dictionary, entry: Dictionary) -> int:
	var item: ItemData = entry["item"]
	if is_same(counts, _sold) and _is_one_time(item):
		return 0 if Inventory.count(item.id) > 0 else 1
	var limit: int = entry["limit"]
	if limit == 0:
		return -1
	var traded: int = counts.get(_stock.id, {}).get(item.id, 0)
	return maxi(0, limit - traded)

## Weapons and armor: the row greys out as OWNED while the player has one
func _is_one_time(item: ItemData) -> bool:
	return item is EquipmentData and item.category != ItemData.Category.CONSUMABLE

## Count amount traded of id under open stock
func _count(counts: Dictionary, id: StringName, amount: int) -> void:
	var per_item: Dictionary = counts.get_or_add(_stock.id, {})
	per_item[id] = per_item.get(id, 0) + amount

## Collect ids in player's hands. Empty if no player
func _in_hand() -> Dictionary:
	var ids := {}
	if _player == null:
		return ids
	for hand in HANDS:
		var item := _player.equipment.get_equipped(hand)
		if item != null:
			ids[item.id] = true
	return ids

## Highlight nearest open row to i, looking down first. Else shown tab
func _focus_near(i: int) -> void:
	for j in range(i, _rows.size()) + range(i - 1, -1, -1):
		if _rows[j].focus_mode != Control.FOCUS_NONE:
			_rows[j].grab_focus()
			return
	if _switch.visible:
		(_buy_tab if _buying else _sell_tab).grab_focus()

## Show new balance, add change to its note, then redraw prices
func _on_balance_changed(new_balance: int) -> void:
	var change := new_balance - _balance_shown
	_balance_shown = new_balance
	_balance.text = str(new_balance)
	if not visible:
		return
	_change_total += change
	_change.text = "%+d" % _change_total
	_change_tween = _flash(_change, _change_tween)
	_change_tween.finished.connect(func() -> void: _change_total = 0)
	_refresh()

## Play deny sound when a buy is refused for money
func _play_deny() -> void:
	if deny_sound == null:
		return
	_deny_audio.stream = deny_sound
	_deny_audio.volume_db = deny_volume_db
	_deny_audio.play()

## Show text on message line, then fade it
func _say(text: String) -> void:
	_message.text = text
	_message_tween = _flash(_message, _message_tween)

## Show label, hold, then fade it. Replaces its running fade
func _flash(label: Label, running: Tween) -> Tween:
	if running != null:
		running.kill()
	label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(NOTE_TIME)
	tween.tween_property(label, ^"modulate:a", 0.0, FADE_TIME)
	return tween

## Clear money change and message
func _hide_notes() -> void:
	for tween in [_change_tween, _message_tween]:
		if tween != null:
			tween.kill()
	_change_total = 0
	_change.modulate.a = 0.0
	_message.modulate.a = 0.0

## Copy counts with text ids for saving
func _counts_to_save(counts: Dictionary) -> Dictionary:
	var saved := {}
	for stock_id in counts:
		var per_item := {}
		for item_id in counts[stock_id]:
			per_item[String(item_id)] = counts[stock_id][item_id]
		saved[String(stock_id)] = per_item
	return saved

## Read counts from save. Drop bad map or count with error
func _counts_from_save(raw, list: String) -> Dictionary:
	var counts := {}
	if not (raw is Dictionary):
		push_error("Shop.load_state: %s is not a map" % list)
		return counts
	for stock_key in raw:
		var saved = raw[stock_key]
		if not (saved is Dictionary):
			push_error("Shop.load_state: %s of %s is not a map, dropped" % [list, stock_key])
			continue
		var per_item := {}
		for item_key in saved:
			var value = saved[item_key]
			if not (value is int or value is float) or value < 0:
				push_error("Shop.load_state: bad %s count for %s at %s, dropped" % [list, item_key, stock_key])
				continue
			per_item[StringName(str(item_key))] = int(value)
		if not per_item.is_empty():
			counts[StringName(str(stock_key))] = per_item
	return counts
