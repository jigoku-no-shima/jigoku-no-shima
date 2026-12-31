## Merchant's screen over game: buy from its stock, sell from bag
extends CanvasLayer

signal closed

const COIN := preload("res://ui/hud/coin_big.png")
## Hand slots that get In hand tag. Head is worn, not held
const HANDS: Array[StringName] = [&"right_hand", &"left_hand", &"both_hands"]
const ROW_HEIGHT := 58
const ROW_PADDING := 12
const ROW_FIRE := 0.7
const COIN_SIZE := 20
const ICON_SIZE := 46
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
const Details := preload("res://shop/item_details.gd")
const MerchantNews := preload("res://shop/merchant_news.gd")

## Played when the player can't afford an item
@export var deny_sound: AudioStream = preload("res://assets/sfx/ui/deny.wav")
@export var deny_volume_db: float = 0.0

@onready var _switch: Control = $Screen/Panel/Header/Switch
@onready var _buy_tab: Button = $Screen/Panel/Header/Switch/Buy
@onready var _sell_tab: Button = $Screen/Panel/Header/Switch/Sell
@onready var _balance: Label = $Screen/Panel/Header/Amount
@onready var _change: Label = $Screen/Panel/Header/Change
@onready var _scroll: ScrollContainer = $Screen/Panel/Body/Scroll
@onready var _list: VBoxContainer = $Screen/Panel/Body/Scroll/List
@onready var _divider: Control = $Screen/Panel/Body/Divider
@onready var _details: Details = $Screen/Panel/Body/Details
@onready var _empty: Label = $Screen/Panel/Body/Empty
@onready var _message: Label = $Screen/Panel/Message
@onready var _hint: Label = $Screen/Panel/Hint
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
var _camera: Camera3D
var _balance_shown := 0
# Money change shown beside balance, summed until it fades
var _change_total := 0
var _change_tween: Tween
var _message_tween: Tween
# Copies just bought from each row, summed until its +N fades
var _gains: Array[int] = []
var _gain_tweens: Array[Tween] = []
var _chosen := -1
var _hovered_row: Button
var _trade_box := TradeBox.new()
var _asked_row := -1
var _asked_with_focus := false
var _deny_audio: AudioStreamPlayer
var _open_tween: Tween
var _using_pad := false

func _ready() -> void:
	_deny_audio = AudioStreamPlayer.new()
	_deny_audio.bus = &"SFX"
	add_child(_deny_audio)
	$Screen.add_child(_trade_box)
	_trade_box.follow(_panel)
	_trade_box.answered.connect(_on_answered)
	for tab: Button in [_buy_tab, _sell_tab]:
		tab.pressed.connect(_on_tab_pressed.bind(tab == _buy_tab))
		tab.focus_entered.connect(_on_tab_pressed.bind(tab == _buy_tab))
	Inventory.changed.connect(_refresh)
	Money.balance_changed.connect(_on_balance_changed)
	Save.register("shop", self)
	add_child(MerchantNews.new(COIN))
	_show_hint()
	visible = false

## Close on Escape or B. Drop highlight on mouse move
func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_show_hint()
	if not visible or _trade_box.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

func _show_hint() -> void:
	var pick := "%s to %s" % [ControlsMenu.pad_name(&"ui_accept"), "buy" if _buying else "sell"] if _using_pad else "Click an item to %s it" % ("buy" if _buying else "sell")
	var leave := "%s to close" % ControlsMenu.button_name(&"ui_cancel", _using_pad)
	_hint.text = leave if _empty.visible else "%s   ·   %s" % [pick, leave]

## Highlight chosen row on first key or button press
func _unhandled_input(event: InputEvent) -> void:
	if not visible or _trade_box.visible or get_viewport().gui_get_focus_owner() != null:
		return
	if MenuFocus.NAV_ACTIONS.any(event.is_action_pressed):
		_focus_near(_chosen)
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
	Dialogue.shade_hud(true)
	_show_hud(false)
	_open_tween = MenuFocus.play_open(_open_tween, $Screen, _panel)
	_aim(camera)
	_show_side(not for_sale.is_empty())

func _show_hud(on: bool) -> void:
	for hud in get_tree().get_nodes_in_group(&"hud"):
		for part: NodePath in [^"Coins", ^"Margin"]:
			(hud.get_node(part) as CanvasItem).visible = on

## Hide shop, give camera and mouse back, then unfreeze game
func close() -> void:
	if not visible:
		return
	get_viewport().gui_release_focus()
	_hovered_row = null
	_trade_box.close()
	visible = false
	Dialogue.shade_hud(false)
	_show_hud(true)
	if is_instance_valid(_camera):
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera = null
	if is_instance_valid(_camera_before):
		_camera_before.current = true
	_camera_before = null
	Input.set_mouse_mode(_mouse_mode_before)
	# Unpause after this frame's input
	get_tree().set_deferred(&"paused", false)
	closed.emit()

func _aim(camera: Camera3D) -> void:
	_camera = camera
	if camera == null:
		return
	var view := camera.get_viewport().get_visible_rect().size
	var height := 2.0 * camera.near * tan(deg_to_rad(camera.fov) / 2.0)
	var shift := view.x / 2.0 - ($Screen/NameCard as Control).get_global_rect().get_center().x
	camera.set_frustum(height, Vector2.ZERO, camera.near, camera.far)
	_open_tween.tween_property(camera, ^"frustum_offset", Vector2(shift / view.y * height, 0), MenuFocus.OPEN_TIME)

func save_state() -> Dictionary:
	return {"sold": _counts_to_save(_sold), "bought": _counts_to_save(_bought)}

## Restore counts, keeping unseen stocks and items. {} clears both
func load_state(data: Dictionary) -> void:
	_sold = _counts_from_save(data.get("sold", {}), "sold")
	_bought = _counts_from_save(data.get("bought", {}), "bought")
	_refresh()

## Switch side unless already on it
func _on_tab_pressed(buying: bool) -> void:
	if buying != _buying and not _trade_box.visible:
		_show_side(buying)

## Rebuild list for side, draw it, then choose open row nearest near
func _show_side(buying: bool, near := 0) -> void:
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
	var empty := _rows.is_empty()
	_empty.visible = empty
	_show_hint()
	for part: Control in [_scroll, _divider, _details]:
		part.visible = not empty
	_scroll.scroll_vertical = 0
	_chosen = -1
	_refresh()
	if not empty:
		var open_row := _nearest_open(near)
		_choose(open_row if open_row != -1 else mini(near, _rows.size() - 1))

## Rows the Sell tab shows: all of them, or only items held if the stock asks for that, then the player's own gear
func _sellable_now() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in _all_wanted:
		if not _stock.sell_list_held_only or Inventory.count((entry["item"] as ItemData).id) > 0:
			rows.append(entry)
	if not _all_wanted.is_empty():
		rows.append_array(_old_gear(_items_of(rows)))
	return rows

## Weapons and armor in the bag or worn that aren't in listed yet. None a running mission needs
func _old_gear(listed: Array) -> Array[Dictionary]:
	var gear: Array[Dictionary] = []
	var held := range(Inventory.capacity()).map(func(i: int) -> StringName: return Inventory.slot(i).get("id", &""))
	held.append_array(Inventory.GEAR_PLACES.map(Inventory.gear))
	for id: StringName in held:
		if id == &"" or id in listed:
			continue
		var item := Items.get_item(id)
		if _is_one_time(item) and item.sellable and item.sell_price > 0 and not _is_needed(item.id):
			listed.append(item.id)
			gear.append({"item": item, "price": item.sell_price, "limit": 0})
	return gear

func _is_needed(id: StringName) -> bool:
	return Missions.active().any(func(mission: StringName) -> bool:
		return Missions.get_mission(mission).steps.any(func(step: MissionStep) -> bool: return id in [step.target, step.item]))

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
	row.focus_entered.connect(_update_choice)
	row.focus_exited.connect(_update_choice)
	var ink := Control.new()
	ink.name = "Ink"
	ink.show_behind_parent = true
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.material = InventorySlot.LOOK
	ink.draw.connect(_draw_row_ink.bind(row, ink, i))
	row.draw.connect(ink.queue_redraw)
	row.add_child(ink)
	var line := _box(14)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = ROW_PADDING
	line.offset_right = -ROW_PADDING - 2
	row.add_child(line)
	var icon := _picture("Icon", null, ICON_SIZE)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	line.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", -1)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var name_label := _new_label("Name", &"")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(name_label)
	var notes := _box(10)
	notes.name = "Notes"
	words.add_child(notes)
	for part in ["Kind", "Meta", "Tag"]:
		notes.add_child(_new_label(part, &"MenuNote"))
	(notes.get_node(^"Tag") as Label).text = "In hand"
	var gain := _new_label("Gain", &"ShopPrice")
	gain.modulate.a = 0.0
	line.add_child(gain)
	var price := _box(6)
	line.add_child(price)
	var coin := _picture("Coin", COIN, COIN_SIZE)
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	price.add_child(coin)
	price.add_child(_new_label("Amount", &"ShopPrice"))
	_list.add_child(row)
	return row

## Rows are painted like the bag's slots. The theme's row boxes only give the line its strength
func _draw_row_ink(row: Button, ink: Control, i: int) -> void:
	var chosen := row.has_focus() or row.theme_type_variation == &"ShopRowChosen"
	var box := row.get_theme_stylebox(&"hover" if row.is_hovered() else &"normal") as StyleBoxFlat
	ink.set_instance_shader_parameter(&"box", row.size)
	ink.set_instance_shader_parameter(&"seed", (i % 7) * 13.7)
	ink.set_instance_shader_parameter(&"line", minf(box.border_color.a * 2.0, 1.0))
	ink.set_instance_shader_parameter(&"fire", ROW_FIRE if chosen else 0.0)
	ink.draw_rect(Rect2(Vector2.ZERO, row.size).grow(StatBar.PAD), Color.WHITE)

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
			var at := _scroll.scroll_vertical
			_show_side(false, _chosen)
			_keep_scroll(at)
			return
	var hands := _in_hand()
	var entries := _entries()
	for i in _rows.size():
		if _buying:
			_draw_buy_row(_rows[i], entries[i])
		else:
			_draw_sell_row(_rows[i], entries[i], hands)
	_link_focus()
	_show_details()

func _keep_scroll(at: int) -> void:
	_scroll.scroll_vertical = at
	await get_tree().process_frame
	if visible and _chosen >= 0 and _chosen < _rows.size():
		_scroll.scroll_vertical = at
		_scroll.ensure_control_visible(_rows[_chosen])

func _on_row_hovered(row: Button, inside: bool) -> void:
	if inside:
		_hovered_row = row
	elif _hovered_row == row:
		_hovered_row = null
	_update_choice()

func _update_choice() -> void:
	var row := get_viewport().gui_get_focus_owner() as Button
	if row not in _rows:
		row = _hovered_row
	if row in _rows:
		_choose(_rows.find(row))

func _choose(i: int) -> void:
	if _chosen >= 0 and _chosen < _rows.size():
		_rows[_chosen].theme_type_variation = &"ShopRow"
	_chosen = i
	_rows[i].theme_type_variation = &"ShopRowChosen"
	_show_details()

func _show_details() -> void:
	if _chosen == -1:
		return
	var entry := _entries()[_chosen]
	var closed_text := ""
	if _left(_sold if _buying else _bought, entry) == 0 or (not _buying and _is_all_worn(entry["item"])):
		closed_text = _closed_text(entry)
	var need := maxi(entry["price"] - Money.balance, 0) if _buying and closed_text == "" else 0
	_details.show_item(entry["item"], entry["price"], need, closed_text)

func _closed_text(entry: Dictionary) -> String:
	if not _buying:
		if not _is_all_worn(entry["item"]):
			return "Not buying"
		return "In hand" if _in_hand().has((entry["item"] as ItemData).id) else "Worn"
	return "Owned" if _is_one_time(entry["item"]) else "Sold out"

func _link_focus() -> void:
	var first := _nearest_open(0)
	for i in _rows.size():
		var row := _rows[i]
		row.focus_neighbor_left = row.get_path_to(_buy_tab if _switch.visible else row)
		row.focus_neighbor_right = row.get_path_to(_sell_tab if _switch.visible else row)
		row.focus_neighbor_top = row.get_path_to((_buy_tab if _buying else _sell_tab) if _switch.visible else row) if i == first else ^""
	for tab: Button in [_buy_tab, _sell_tab]:
		tab.focus_neighbor_bottom = tab.get_path_to(_rows[first] if first != -1 else tab)

## Draw buy row: copies left, dim price if short. Sold out once gone, Owned for gear the player has
func _draw_buy_row(row: Button, entry: Dictionary) -> void:
	var left := _left(_sold, entry)
	var one_time := _is_one_time(entry["item"])
	var meta := _label_of(row, "Meta")
	meta.text = "%d left" % left
	meta.visible = left > 0 and not one_time
	_label_of(row, "Tag").visible = false
	_draw_name_and_price(row, entry, left == 0)
	if left != 0 and not Money.can_afford(entry["price"]):
		_label_of(row, "Amount").modulate.a = SHORT_ALPHA
		_coin_of(row).modulate = Color(1, 1, 1, SHORT_ALPHA)

## Draw sell row: count and In hand, dim if none. Not buying at limit
func _draw_sell_row(row: Button, entry: Dictionary, hands: Dictionary) -> void:
	var item: ItemData = entry["item"]
	var out := _left(_bought, entry) == 0 or _is_all_worn(item)
	var held := Inventory.count(item.id)
	var meta := _label_of(row, "Meta")
	meta.text = "×%d" % held
	meta.visible = not out
	_label_of(row, "Tag").visible = not out and held > 0 and hands.has(item.id)
	_draw_name_and_price(row, entry, out)
	if not out and held == 0:
		_label_of(row, "Name").modulate.a = NONE_HELD_ALPHA
		_label_of(row, "Amount").modulate.a = NONE_HELD_ALPHA
		_icon_of(row).modulate.a = NONE_HELD_ALPHA

## Draw icon, name and price, or grey out closed row and skip it on keys
func _draw_name_and_price(row: Button, entry: Dictionary, out: bool) -> void:
	var item: ItemData = entry["item"]
	var name_label := _label_of(row, "Name")
	var amount := _label_of(row, "Amount")
	var icon := _icon_of(row)
	icon.texture = item.icon
	icon.visible = item.icon != null
	icon.modulate.a = CLOSED_ALPHA if out else 1.0
	name_label.text = item.display_name
	var kind := _label_of(row, "Kind")
	kind.text = ItemInfo.kind(item)
	kind.visible = kind.text != ""
	(row.find_child("Notes", true, false) as Control).modulate.a = CLOSED_ALPHA if out else 1.0
	amount.text = _closed_text(entry) if out else str(entry["price"])
	amount.theme_type_variation = &"MenuNote" if out else &"ShopPrice"
	name_label.modulate.a = CLOSED_ALPHA if out else 1.0
	amount.modulate.a = CLOSED_ALPHA if out else 1.0
	var coin := _coin_of(row)
	coin.visible = not out
	coin.modulate = Color.WHITE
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
	_trade_box.ask(item, _buying, entry["price"], Inventory.count(item.id), most, 0 if _buying else _last_weapon_at(item))

func _on_answered(amount: int) -> void:
	if amount > 0:
		_trade(_asked_row, amount)
	else:
		Dialogue.sounds.back()
	if _asked_with_focus:
		_focus_near(_asked_row)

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
	var spare := _spare(entry["item"])
	var left := _left(_bought, entry)
	return spare if left == -1 else mini(spare, left)

## Copies the player isn't wearing or holding
func _spare(item: ItemData) -> int:
	var worn := Inventory.is_worn(item.id) or _player != null and item is EquipmentData and _player.equipment.is_equipped(item)
	return maxi(Inventory.count(item.id) - int(worn), 0)

func _is_all_worn(item: ItemData) -> bool:
	return Inventory.count(item.id) > 0 and _spare(item) == 0

## How many sold of item leave the player with no weapon. 0 if some other weapon stays
func _last_weapon_at(item: ItemData) -> int:
	if item.category != ItemData.Category.WEAPON:
		return 0
	for i in Inventory.capacity():
		var entry := Inventory.slot(i)
		if not entry.is_empty() and entry["id"] != item.id and Items.get_item(entry["id"]).category == ItemData.Category.WEAPON:
			return 0
	return Inventory.count(item.id)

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
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.play_item_sound()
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
		_say("Inventory full")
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
	if _spare(entry["item"]) < amount:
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

## Weapons and armor: the row greys out as Owned while the player has one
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

## Highlight nearest open row to i. Else shown tab
func _focus_near(i: int) -> void:
	var open_row := _nearest_open(i)
	if open_row != -1:
		_rows[open_row].grab_focus()
	elif _switch.visible:
		(_buy_tab if _buying else _sell_tab).grab_focus()

func _nearest_open(i: int) -> int:
	i = maxi(i, 0)
	for j in range(i, _rows.size()) + range(i - 1, -1, -1):
		if j < _rows.size() and _rows[j].focus_mode != Control.FOCUS_NONE:
			return j
	return -1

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
	Dialogue.sounds.hush()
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
