extends GutTest

const SHOP_SCENE := preload("res://shop/shop.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HOTBAR_SCENE := preload("res://ui/hotbar/hotbar.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const FISH := Fixtures.FISH
const SWORD := Fixtures.SWORD
const BAIT := Fixtures.BAIT
const REAL_SWORD := &"sword"
const LONG := &"test_long_name"
const MENU_THEME := preload("res://menu/menu_theme.tres")
const SCROLL_ROWS := 14
const PICTURED := &"test_pictured"


class EscapeProbe extends Node:
	var escapes := 0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			escapes += 1


var _shop: Node


func before_all() -> void:
	Fixtures.register_items()
	if not Items.exists(LONG):
		var long := Fixtures.make(LONG, ItemData.Category.CROP, 99, 5, 1)
		long.display_name = "Lantern Of The Drowned Fisherman King"
		Items.register(long)
	for i in SCROLL_ROWS:
		var id := StringName("test_scroll_%d" % i)
		if not Items.exists(id):
			Items.register(Fixtures.make(id, ItemData.Category.CROP, 99, 5, 1))
	if not Items.exists(PICTURED):
		var pictured := Fixtures.make(PICTURED, ItemData.Category.TOOL, 99, 5, 1)
		pictured.icon = PlaceholderTexture2D.new()
		Items.register(pictured)


func before_each() -> void:
	Inventory.load_state({})
	Money.set_balance(100)
	_shop = add_child_autofree(SHOP_SCENE.instantiate())


func after_each() -> void:
	get_tree().paused = false
	Dialogue.active = false


func after_all() -> void:
	Inventory.load_state({})
	Money.set_balance(0)


func _entry(id: StringName, price := 0, limit := 0) -> StockEntry:
	var entry := StockEntry.new()
	entry.item_id = id
	entry.price = price
	entry.limit = limit
	return entry


func _stock(sells: Array, buys: Array = []) -> ShopStock:
	var stock := ShopStock.new()
	stock.id = &"test_shop"
	stock.sells.assign(sells)
	stock.buys.assign(buys)
	return stock


func _open(stock: ShopStock, camera: Camera3D = null) -> void:
	_shop.open(stock, "Hana", camera)
	get_tree().paused = false


func _reopen(stock: ShopStock) -> void:
	_shop.close()
	get_tree().paused = false
	_open(stock)


func _row(i: int) -> Button:
	return _shop._rows[i]


func _part(i: int, part: String) -> Label:
	return _shop._label_of(_row(i), part)


func _press(i: int) -> void:
	_row(i).pressed.emit()
	if _box().visible:
		_box()._yes.pressed.emit()


func _box() -> TradeBox:
	return _shop._trade_box


func _step(button: Button) -> void:
	button.button_down.emit()
	button.button_up.emit()


func _round_trip() -> Dictionary:
	return JSON.parse_string(JSON.stringify(_shop.save_state()))


func _free_old_rows() -> void:
	await wait_process_frames(1)


func _bag(layout: Dictionary) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	for i in layout:
		slots[i] = {"id": String(layout[i][0]), "count": layout[i][1]}
	Inventory.load_state({"slots": slots})


func _push(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _key(keycode: Key, pressed := true, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = pressed
	key.echo = echo
	_push(key)


func _tap(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_push(press)
	var release := press.duplicate() as InputEventJoypadButton
	release.pressed = false
	_push(release)


func test_open_freezes_game_frees_mouse_and_lists_stock() -> void:
	_shop.open(_stock([_entry(FISH), _entry(SWORD, 45)]), "Hana")
	assert_true(_shop.visible)
	assert_true(get_tree().paused)
	assert_eq(Input.get_mouse_mode(), Input.MOUSE_MODE_VISIBLE)
	assert_eq(_shop._title.text, "Hana")
	assert_eq(_shop._balance.text, "100")
	assert_eq(_shop._rows.size(), 2)
	assert_eq(_part(0, "Amount").text, "10")
	assert_eq(_part(1, "Amount").text, "45")


func test_buying_takes_money_and_adds_the_item() -> void:
	_open(_stock([_entry(FISH)]))
	_press(0)
	assert_eq(Money.balance, 90)
	assert_eq(Inventory.count(FISH), 1)


func test_short_of_money_takes_nothing_and_says_so() -> void:
	Money.set_balance(5)
	_open(_stock([_entry(FISH)]))
	assert_almost_eq(_part(0, "Amount").modulate.a, _shop.SHORT_ALPHA, 0.001, "price dimmed")
	assert_eq(_shop._coin_of(_row(0)).modulate, Color(1, 1, 1, _shop.SHORT_ALPHA), "coin loses its red")
	assert_false(_row(0).disabled, "still selectable")
	_row(0).pressed.emit()
	assert_false(_box().visible, "never asks")
	assert_eq(Money.balance, 5)
	assert_eq(Inventory.count(FISH), 0)
	assert_eq(_part(0, "Gain").modulate.a, 0.0, "no +1")
	assert_eq(_shop._message.text, "Not enough money")
	assert_eq(_shop._message.modulate.a, 1.0)


func test_full_bag_takes_nothing_and_says_so() -> void:
	Inventory.add(SWORD, Inventory.capacity())
	_open(_stock([_entry(FISH)]))
	_row(0).pressed.emit()
	assert_false(_box().visible, "never asks")
	assert_eq(Money.balance, 100)
	assert_eq(Inventory.count(FISH), 0)
	assert_eq(_shop._message.text, "Inventory full")


func test_limited_item_sells_out_and_stays_sold_out_after_save() -> void:
	var stock := _stock([_entry(BAIT, 0, 2)])
	_open(stock)
	assert_eq(_part(0, "Meta").text, "2 left")
	_press(0)
	assert_eq(_part(0, "Meta").text, "1 left")
	_press(0)
	assert_eq(_part(0, "Amount").text, "Sold out")
	assert_true(_row(0).disabled)
	assert_eq(_row(0).focus_mode, Control.FOCUS_NONE, "keys skip it")
	assert_almost_eq(_part(0, "Name").modulate.a, _shop.CLOSED_ALPHA, 0.001)
	assert_false(_part(0, "Meta").visible, "no copies left line")
	assert_false(_shop._coin_of(_row(0)).visible, "no coin")
	_press(0)
	assert_eq(Inventory.count(BAIT), 2, "no third sale")
	var saved := _round_trip()
	_shop.load_state({})
	_reopen(stock)
	assert_eq(_part(0, "Meta").text, "2 left", "New Game clears it")
	_shop.load_state(saved)
	_reopen(stock)
	assert_eq(_part(0, "Amount").text, "Sold out")
	await _free_old_rows()


func test_gear_shows_owned_only_while_held() -> void:
	var stock := _stock([_entry(&"sword", 10)])
	_open(stock)
	assert_eq(_part(0, "Amount").text, "10")
	_press(0)
	assert_eq(Inventory.count(&"sword"), 1)
	assert_eq(_part(0, "Amount").text, "Owned")
	_press(0)
	assert_eq(Inventory.count(&"sword"), 1, "no second copy")
	Inventory.remove(&"sword", 1)
	_reopen(stock)
	assert_eq(_part(0, "Amount").text, "10", "buyable again once gone")
	_press(0)
	assert_eq(Inventory.count(&"sword"), 1)
	await _free_old_rows()


func test_unlimited_item_never_sells_out() -> void:
	_open(_stock([_entry(BAIT)]))
	for i in 7:
		_press(0)
	assert_eq(Inventory.count(BAIT), 7)
	assert_false(_part(0, "Meta").visible, "no copies left line")
	assert_false(_row(0).disabled)
	assert_eq(_shop.save_state(), {"sold": {}, "bought": {}}, "nothing to save")


func test_sell_side_lists_only_what_the_merchant_buys() -> void:
	_bag({0: [SWORD, 1], 1: [BAIT, 3]})
	_open(_stock([_entry(FISH)], [_entry(FISH), _entry(BAIT)]))
	_shop._sell_tab.pressed.emit()
	assert_eq(_shop._rows.size(), 2, "sword not listed")
	assert_eq(_part(0, "Meta").text, "×0")
	assert_almost_eq(_part(0, "Name").modulate.a, _shop.NONE_HELD_ALPHA, 0.001, "none held, dimmed")
	assert_almost_eq(_part(0, "Amount").modulate.a, _shop.NONE_HELD_ALPHA, 0.001, "price dimmed too")
	assert_eq(_shop._coin_of(_row(0)).modulate, Color.WHITE, "coin keeps its own colors")
	assert_false(_row(0).disabled, "still selectable")
	assert_eq(_part(1, "Meta").text, "×3")
	assert_eq(_part(1, "Amount").text, "1")
	_row(0).pressed.emit()
	assert_false(_box().visible, "never asks")
	assert_eq(_shop._message.text, "None to sell")
	assert_eq(Money.balance, 100)
	await _free_old_rows()


func test_selling_pays_and_takes_from_the_grid_first() -> void:
	_bag({2: [BAIT, 2], 16: [BAIT, 2]})
	_open(_stock([], [_entry(BAIT)]))
	_press(0)
	assert_eq(Money.balance, 101)
	assert_eq(Inventory.slot(2)["count"], 1)
	assert_eq(Inventory.slot(16)["count"], 2, "hotbar copy kept")


func test_buy_limit_greys_the_row_and_survives_save() -> void:
	Inventory.add(FISH, 5)
	var stock := _stock([], [_entry(FISH, 0, 2)])
	_open(stock)
	_press(0)
	_press(0)
	assert_eq(_part(0, "Amount").text, "Not buying")
	assert_true(_row(0).disabled)
	_press(0)
	assert_eq(Inventory.count(FISH), 3, "no third sale")
	assert_false(_part(0, "Meta").visible, "count hides")
	var saved := _round_trip()
	_shop.load_state({})
	_reopen(stock)
	assert_eq(_part(0, "Amount").text, "4")
	_shop.load_state(saved)
	_reopen(stock)
	assert_eq(_part(0, "Amount").text, "Not buying")
	await _free_old_rows()


func test_enter_asks_with_no_highlighted_and_held_enter_answers_nothing() -> void:
	_open(_stock([_entry(FISH)]))
	_row(0).grab_focus()
	_key(KEY_ENTER)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	assert_true(_box().visible, "asks first")
	assert_true(_box()._no.has_focus(), "No highlighted")
	assert_eq(Inventory.count(FISH), 0, "held Enter buys nothing")
	_box()._yes.grab_focus()
	_key(KEY_ENTER)
	_key(KEY_ENTER, false)
	assert_false(_box().visible)
	assert_eq(Inventory.count(FISH), 1)
	assert_eq(Money.balance, 90)
	assert_true(_row(0).has_focus(), "highlight back on the row")


func test_box_names_the_trade() -> void:
	_bag({0: [BAIT, 3]})
	_open(_stock([_entry(FISH)], [_entry(BAIT)]))
	_row(0).pressed.emit()
	assert_eq(_box()._name.text, Items.get_item(FISH).display_name)
	assert_eq(_box()._tag.text, "Buy")
	assert_eq(_box()._count.text, "1")
	assert_eq(_box()._total.text, "10")
	assert_eq(_box()._have.text, "You have 0")
	assert_eq(_box()._yes.text, "Yes")
	assert_eq(_box()._no.text, "No")
	_box()._no.pressed.emit()
	_shop._sell_tab.pressed.emit()
	_row(0).pressed.emit()
	assert_eq(_box()._name.text, Items.get_item(BAIT).display_name)
	assert_eq(_box()._tag.text, "Sell")
	assert_eq(_box()._total.text, "1")
	assert_eq(_box()._have.text, "You have 3")
	await _free_old_rows()


func test_no_trades_nothing() -> void:
	_bag({0: [BAIT, 3]})
	_open(_stock([_entry(FISH)], [_entry(BAIT)]))
	_row(0).pressed.emit()
	_box()._no.pressed.emit()
	assert_false(_box().visible)
	assert_eq(Money.balance, 100, "nothing bought")
	assert_eq(Inventory.count(FISH), 0)
	_shop._sell_tab.pressed.emit()
	_row(0).pressed.emit()
	_box()._no.pressed.emit()
	assert_eq(Inventory.count(BAIT), 3, "nothing sold")
	assert_eq(Money.balance, 100)
	await _free_old_rows()


func test_selling_asks_then_pays() -> void:
	_bag({0: [BAIT, 3]})
	_open(_stock([], [_entry(BAIT)]))
	_row(0).pressed.emit()
	assert_true(_box().visible, "asks first")
	assert_eq(Inventory.count(BAIT), 3)
	_box()._yes.pressed.emit()
	assert_eq(Inventory.count(BAIT), 2)
	assert_eq(Money.balance, 101)


func test_escape_and_b_answer_no_and_keep_the_shop_open() -> void:
	var stock := _stock([_entry(FISH)])
	_open(stock)
	for close: Callable in [_key.bind(KEY_ESCAPE), _tap.bind(JOY_BUTTON_B)]:
		_row(0).pressed.emit()
		close.call()
		assert_false(_box().visible, "box closed")
		assert_true(_shop.visible, "shop stays")
		assert_eq(Money.balance, 100, "nothing bought")


func test_closing_the_shop_closes_the_box() -> void:
	_open(_stock([_entry(FISH)]))
	_row(0).pressed.emit()
	_shop.close()
	assert_false(_box().visible)
	assert_eq(Money.balance, 100)
	await _free_old_rows()


func test_minus_plus_and_max_pick_how_many_to_sell() -> void:
	_bag({0: [BAIT, 5], 1: [BAIT, 5], 2: [BAIT, 2]})
	_open(_stock([], [_entry(BAIT)]))
	_row(0).pressed.emit()
	var box := _box()
	_step(box._less)
	assert_eq(box._count.text, "1", "never below one")
	_step(box._more)
	_step(box._more)
	assert_eq(box._count.text, "3")
	assert_eq(box._total.text, "3")
	box._max.pressed.emit()
	assert_eq(box._count.text, "12", "max is all held")
	_step(box._more)
	assert_eq(box._count.text, "12", "never above max")
	_step(box._less)
	box._yes.pressed.emit()
	assert_eq(Inventory.count(BAIT), 1)
	assert_eq(Money.balance, 111)


func test_buying_max_is_what_you_can_afford_carry_and_find() -> void:
	Money.set_balance(25)
	_open(_stock([_entry(FISH), _entry(BAIT, 0, 3)]))
	_row(0).pressed.emit()
	_box()._max.pressed.emit()
	assert_eq(_box()._count.text, "2", "25 coins buy two at 10")
	_box()._no.pressed.emit()
	_row(1).pressed.emit()
	_box()._max.pressed.emit()
	assert_eq(_box()._count.text, "3", "only three in stock")
	_box()._no.pressed.emit()
	Money.set_balance(1000)
	var layout := {0: [FISH, 97]}
	for i in range(1, Inventory.capacity()):
		layout[i] = [SWORD, 1]
	_bag(layout)
	_row(0).pressed.emit()
	_box()._max.pressed.emit()
	assert_eq(_box()._count.text, "2", "room for two more")
	_box()._yes.pressed.emit()
	assert_eq(Inventory.count(FISH), 99)
	assert_eq(Money.balance, 980)
	assert_eq(_part(0, "Gain").text, "+2", "gain counts the whole buy")


func test_buying_three_of_a_limited_item_sells_it_out() -> void:
	_open(_stock([_entry(BAIT, 0, 3)]))
	_row(0).pressed.emit()
	_box()._max.pressed.emit()
	_box()._yes.pressed.emit()
	assert_eq(Inventory.count(BAIT), 3)
	assert_eq(_part(0, "Amount").text, "Sold out")


func test_holding_plus_keeps_counting_until_let_go() -> void:
	_bag({0: [BAIT, 5], 1: [BAIT, 5]})
	_open(_stock([], [_entry(BAIT)]))
	_row(0).pressed.emit()
	var box := _box()
	box._more.button_down.emit()
	assert_eq(box._count.text, "2", "first step on press")
	box._process(0.3)
	assert_eq(box._count.text, "2", "waits before repeating")
	box._process(0.2)
	assert_eq(box._count.text, "4", "then repeats")
	box._more.button_up.emit()
	box._process(1.0)
	assert_eq(box._count.text, "4", "stops when let go")


func test_keys_stay_inside_the_box() -> void:
	_open(_stock([_entry(FISH), _entry(BAIT)]))
	_row(0).pressed.emit()
	var box := _box()
	for start: Button in [box._less, box._max, box._no, box._yes]:
		for key: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
			start.grab_focus()
			_key(key)
			var focused := get_viewport().gui_get_focus_owner()
			assert_true(focused != null and box.is_ancestor_of(focused), "%s from %s" % [OS.get_keycode_string(key), start.text])


func test_mouse_cannot_reach_the_rows_behind_the_box() -> void:
	_open(_stock([_entry(FISH)]))
	_row(0).pressed.emit()
	assert_eq(_box().mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_true(_box().get_index() > _shop._panel.get_index(), "drawn over the list")


func test_gear_in_hand_is_shown_but_never_sold() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	add_child_autofree(HOTBAR_SCENE.instantiate())
	_bag({15: [REAL_SWORD, 1]})
	player.equip(REAL_SWORD)
	_open(_stock([], [_entry(REAL_SWORD, 5)]))
	assert_eq(_part(0, "Amount").text, "In hand")
	assert_true(_row(0).disabled)
	_press(0)
	assert_eq(Inventory.count(REAL_SWORD), 1)
	assert_eq(Money.balance, 100)


func test_every_merchant_buys_old_gear_but_not_what_is_worn() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	_bag({0: [&"axe", 1], 1: [&"hat", 1], 2: [&"halo", 1], 3: [&"fishing_hat", 1], 4: [&"torch", 1], 15: [REAL_SWORD, 2], 16: [&"gate_seal", 1]})
	player.equip(&"hat")
	_open(_stock([], [_entry(FISH)]))
	var ids: Array = _shop._items_of(_shop._wanted)
	assert_eq(ids, [FISH, &"axe", REAL_SWORD, &"hat"])
	assert_eq(_part(3, "Amount").text, "Worn")
	assert_true(_row(3).disabled)
	assert_eq(_part(1, "Amount").text, "35")
	_press(1)
	assert_eq(Inventory.count(&"axe"), 0)
	assert_eq(Money.balance, 135)
	await _free_old_rows()


func test_a_shield_waiting_for_a_free_hand_is_not_for_sale() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	_bag({0: [&"shield", 1], 1: [&"axe", 1]})
	player.equip(&"shield")
	player.equip(&"axe")
	assert_false(player.equipment.is_equipped(Items.get_item(&"shield") as EquipmentData))
	assert_eq(_shop._spare(Items.get_item(&"shield")), 0)


func test_last_weapon_is_asked_about_twice() -> void:
	_bag({0: [REAL_SWORD, 1], 1: [&"hat", 1]})
	_open(_stock([], [_entry(FISH)]))
	_row(1).pressed.emit()
	_box()._yes.pressed.emit()
	assert_true(_box().visible, "asks again")
	assert_true(_box()._warning.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), _box()._no)
	assert_eq(Inventory.count(REAL_SWORD), 1)
	_box()._no.pressed.emit()
	assert_eq(Inventory.count(REAL_SWORD), 1, "kept")
	_row(1).pressed.emit()
	assert_false(_box()._warning.visible, "starts over")
	_box()._yes.pressed.emit()
	_box()._yes.pressed.emit()
	assert_false(_box().visible)
	assert_eq(Inventory.count(REAL_SWORD), 0)
	_press(1)
	assert_eq(Inventory.count(&"hat"), 0, "a hat is asked about once")
	await _free_old_rows()


func test_mallet_stays_while_its_mission_runs() -> void:
	_bag({0: [&"wooden_mallet", 1], 1: [&"axe", 1]})
	Missions.load_state({"active": ["foul_water"], "steps": {"foul_water": 3}})
	_open(_stock([], [_entry(FISH)]))
	assert_eq(_shop._items_of(_shop._wanted), [FISH, &"axe"])
	Missions.load_state({"done": ["foul_water"]})
	_reopen(_stock([], [_entry(FISH)]))
	assert_eq(_shop._items_of(_shop._wanted), [FISH, &"wooden_mallet", &"axe"])
	Missions.load_state({})
	await _free_old_rows()


func test_no_merchant_asks_as_little_as_gear_sells_for() -> void:
	for file in ["genzo", "island_merchants"]:
		var stock: ShopStock = load("res://shop/stocks/%s.tres" % file)
		for entry in stock.sells:
			var item := Items.get_item(entry.item_id)
			if item is EquipmentData and item.category != ItemData.Category.CONSUMABLE:
				assert_between(item.sell_price, 1, entry.price / 2, String(item.id))


func test_merchant_camera_on_open_and_old_one_back_on_close() -> void:
	var before := Camera3D.new()
	add_child_autofree(before)
	before.make_current()
	var merchant := Camera3D.new()
	add_child_autofree(merchant)
	watch_signals(_shop)
	_open(_stock([_entry(FISH)]), merchant)
	assert_true(merchant.current)
	_shop.close()
	assert_true(before.current)
	assert_false(_shop.visible)
	assert_signal_emitted(_shop, "closed")


func test_escape_and_b_close_without_reaching_the_game() -> void:
	var probe: EscapeProbe = add_child_autofree(EscapeProbe.new())
	var stock := _stock([_entry(FISH)])
	_shop.open(stock, "Hana")
	_key(KEY_ESCAPE)
	assert_false(_shop.visible)
	assert_eq(probe.escapes, 0, "Escape never reaches the game")
	assert_true(get_tree().paused, "game frozen until frame ends")
	await get_tree().process_frame
	assert_false(get_tree().paused)
	_open(stock)
	_tap(JOY_BUTTON_B)
	assert_false(_shop.visible)
	await _free_old_rows()


func test_empty_list_hides_its_side_and_the_switch() -> void:
	var sells_only := _stock([_entry(FISH)])
	var buys_only := _stock([], [_entry(FISH)])
	var both := _stock([_entry(FISH)], [_entry(FISH)])
	_open(sells_only)
	assert_false(_shop._switch.visible)
	assert_true(_shop._buying)
	_reopen(buys_only)
	assert_false(_shop._switch.visible)
	assert_false(_shop._buying, "opens on the sell side")
	_reopen(both)
	assert_true(_shop._switch.visible)
	assert_true(_shop._buying)
	await _free_old_rows()


func test_open_refuses_while_paused_or_in_a_dialogue() -> void:
	var stock := _stock([_entry(FISH)])
	get_tree().paused = true
	_shop.open(stock, "Hana")
	assert_false(_shop.visible, "paused")
	get_tree().paused = false
	Dialogue.active = true
	_shop.open(stock, "Hana")
	assert_false(_shop.visible, "in a dialogue")


func test_open_refuses_a_stock_it_cannot_show() -> void:
	var no_id := _stock([_entry(FISH)])
	no_id.id = &""
	_shop.open(null, "Hana")
	_shop.open(no_id, "Hana")
	_shop.open(_stock([]), "Hana")
	assert_false(_shop.visible)
	assert_push_error("needs a stock with an id")
	assert_push_error("needs a stock with an id")
	assert_push_error("test_shop has nothing to trade")


func test_keys_move_off_a_row_that_sells_out() -> void:
	_open(_stock([_entry(SWORD, 0, 1), _entry(FISH)]))
	_row(0).grab_focus()
	_press(0)
	assert_true(_row(1).has_focus())


func test_buying_shows_plus_on_the_row_counting_up_until_it_fades() -> void:
	_open(_stock([_entry(FISH), _entry(BAIT)]))
	_press(0)
	assert_eq(_part(0, "Gain").text, "+1")
	assert_eq(_part(0, "Gain").modulate.a, 1.0)
	_press(0)
	assert_eq(_part(0, "Gain").text, "+2", "counts up before it fades")
	assert_eq(_part(1, "Gain").modulate.a, 0.0, "other rows quiet")
	await wait_seconds(_shop.NOTE_TIME + _shop.FADE_TIME + 0.2)
	assert_eq(_part(0, "Gain").modulate.a, 0.0, "faded")
	_press(0)
	assert_eq(_part(0, "Gain").text, "+1", "starts over")


func test_long_name_never_pushes_the_price_out() -> void:
	_open(_stock([_entry(LONG)]))
	await wait_process_frames(2)
	var name_end := _part(0, "Name").get_global_rect().end.x
	assert_lt(name_end, _shop._coin_of(_row(0)).get_global_rect().position.x, "name stops before the coin")
	assert_true(_row(0).get_global_rect().encloses(_part(0, "Amount").get_global_rect()), "price inside the row")


func test_balance_shows_the_change_summed() -> void:
	_open(_stock([_entry(FISH)]))
	_press(0)
	_press(0)
	assert_eq(_shop._balance.text, "80")
	assert_eq(_shop._change.text, "-20")
	assert_eq(_shop._change.modulate.a, 1.0)


func test_load_drops_bad_counts_and_keeps_unknown_stocks() -> void:
	_shop.load_state({
		"sold": {"far_shop": {"ghost": 3.0, "bad": "x", "neg": -1}},
		"bought": "nope",
	})
	assert_push_error("bad sold count for bad at far_shop")
	assert_push_error("bad sold count for neg at far_shop")
	assert_push_error("bought is not a map")
	assert_eq(_shop.save_state(), {"sold": {"far_shop": {"ghost": 3}}, "bought": {}})


func _long_stock() -> ShopStock:
	var entries := []
	for i in SCROLL_ROWS:
		entries.append(_entry(StringName("test_scroll_%d" % i)))
	return _stock(entries)


func test_long_list_scrolls_and_panel_stays_on_screen() -> void:
	_open(_long_stock())
	await wait_process_frames(2)
	assert_eq(_shop._rows.size(), SCROLL_ROWS)
	assert_true(_shop._scroll.get_v_scroll_bar().visible, "scroll bar shown")
	var panel: Control = _shop.get_node("Screen/Panel")
	assert_true(_shop.get_viewport().get_visible_rect().encloses(panel.get_global_rect()), "panel fits on screen")


func test_focus_on_a_far_row_scrolls_it_into_view() -> void:
	_open(_long_stock())
	await wait_process_frames(2)
	_row(SCROLL_ROWS - 1).grab_focus()
	await wait_process_frames(2)
	assert_gt(_shop._scroll.scroll_vertical, 0)
	assert_true(_shop._scroll.get_global_rect().encloses(_row(SCROLL_ROWS - 1).get_global_rect()), "last row in view")


func test_reopening_starts_at_the_top() -> void:
	_open(_long_stock())
	await wait_process_frames(2)
	_row(SCROLL_ROWS - 1).grab_focus()
	await wait_process_frames(2)
	_reopen(_long_stock())
	await wait_process_frames(2)
	assert_eq(_shop._scroll.scroll_vertical, 0)


func test_row_shows_the_item_icon_or_nothing() -> void:
	_open(_stock([_entry(PICTURED), _entry(FISH)]))
	assert_true(_shop._icon_of(_row(0)).visible)
	assert_eq(_shop._icon_of(_row(0)).texture, Items.get_item(PICTURED).icon)
	assert_false(_shop._icon_of(_row(1)).visible, "no icon, name only")


func test_row_icon_is_smoothed_with_mipmaps() -> void:
	_open(_stock([_entry(PICTURED)]))
	assert_eq(_shop._icon_of(_row(0)).texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)


func test_sold_out_row_dims_its_icon() -> void:
	_open(_stock([_entry(PICTURED, 5, 1)]))
	_press(0)
	assert_almost_eq(_shop._icon_of(_row(0)).modulate.a, _shop.CLOSED_ALPHA, 0.001)


func test_short_list_has_no_scroll_bar() -> void:
	_open(_stock([_entry(FISH)]))
	await wait_process_frames(2)
	assert_false(_shop._scroll.get_v_scroll_bar().visible)


func _details() -> Node:
	return _shop._details


func test_details_start_on_the_first_open_row() -> void:
	Inventory.add(REAL_SWORD, 1)
	_open(_stock([_entry(REAL_SWORD, 50), _entry(FISH)]))
	assert_eq(_details()._name.text, Items.get_item(FISH).display_name, "skips the owned sword")
	assert_eq(_row(1).theme_type_variation, &"ShopRowChosen")
	assert_eq(_row(0).theme_type_variation, &"ShopRow")


func test_details_follow_the_highlight_and_the_pointer() -> void:
	_open(_stock([_entry(FISH, 10), _entry(REAL_SWORD, 50)]))
	_row(1).grab_focus()
	assert_eq(_details()._name.text, "Sword")
	assert_eq(_details()._kind.text, "Weapon")
	assert_eq(_details()._price.text, "50")
	assert_eq(_details()._have.text, "You have 0")
	assert_eq(_details()._description.text, Items.get_item(REAL_SWORD).description)
	assert_eq(_details().lines(), PackedStringArray(["+12 Attack"]))
	_row(0).mouse_entered.emit()
	assert_eq(_details()._name.text, "Sword", "the highlight wins over a resting pointer")
	get_viewport().gui_release_focus()
	assert_eq(_details()._name.text, Items.get_item(FISH).display_name)
	_row(0).mouse_exited.emit()
	assert_eq(_details()._name.text, Items.get_item(FISH).display_name, "stays on the last item")


func test_details_compare_with_what_is_worn() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	Inventory.add(REAL_SWORD, 1)
	player.equip(REAL_SWORD)
	_open(_stock([_entry(&"katana", 90)]))
	assert_eq(_details().lines(), PackedStringArray(["+50 Attack", "vs Sword", "+38 Attack"]))


func test_details_say_how_much_is_missing_and_why_a_row_is_closed() -> void:
	_open(_stock([_entry(FISH, 135), _entry(REAL_SWORD, 50)]))
	assert_true(_details()._need.visible)
	assert_eq(_details()._need.text, "Need 35 more")
	_row(1).grab_focus()
	assert_false(_details()._need.visible)
	assert_true(_details()._coin.visible)
	_press(1)
	_row(1).mouse_entered.emit()
	get_viewport().gui_release_focus()
	assert_eq(_details()._price.text, "Owned")
	assert_false(_details()._coin.visible)
	assert_eq(_details()._have.text, "You have 1")


func test_empty_sell_list_says_so_and_keys_reach_the_tabs() -> void:
	var stock := _stock([_entry(FISH)], [_entry(BAIT)])
	stock.sell_list_held_only = true
	_open(stock)
	await wait_process_frames(2)
	assert_false(_shop._empty.visible)
	_shop._sell_tab.grab_focus()
	assert_true(_shop._empty.is_visible_in_tree())
	assert_false(_details().visible)
	assert_false(_shop._scroll.visible)
	_key(KEY_LEFT)
	assert_true(_shop._buy_tab.has_focus())
	assert_true(_shop._buying)
	assert_true(_details().visible)
	await _free_old_rows()


func test_selling_the_last_item_empties_the_list() -> void:
	_bag({0: [BAIT, 1]})
	var stock := _stock([], [_entry(BAIT)])
	stock.sell_list_held_only = true
	_open(stock)
	_press(0)
	assert_true(_shop._empty.visible)
	assert_eq(Money.balance, 101)
	await _free_old_rows()


func test_left_right_and_up_reach_the_tabs_from_a_row() -> void:
	_bag({0: [BAIT, 3]})
	_open(_stock([_entry(FISH), _entry(SWORD)], [_entry(BAIT)]))
	await wait_process_frames(2)
	_row(1).grab_focus()
	_key(KEY_RIGHT)
	assert_false(_shop._buying, "right shows Sell")
	assert_true(_shop._sell_tab.has_focus())
	await wait_process_frames(2)
	_key(KEY_DOWN)
	assert_true(_row(0).has_focus())
	_key(KEY_UP)
	assert_true(_shop._sell_tab.has_focus(), "up keeps the side")
	_key(KEY_LEFT)
	assert_true(_shop._buying, "left shows Buy")
	await _free_old_rows()


func test_merchant_moves_left_of_the_panel_and_the_view_is_put_back() -> void:
	var merchant := Camera3D.new()
	add_child_autofree(merchant)
	var ahead := Vector3(0, 0, -3)
	var before := merchant.global_transform
	_open(_stock([_entry(FISH)]), merchant)
	await wait_seconds(MenuFocus.OPEN_TIME + 0.2)
	assert_almost_eq(merchant.unproject_position(ahead).x, _shop._title.get_global_rect().get_center().x, 1.0, "over their name")
	assert_eq(merchant.global_transform, before, "the camera itself never moves")
	_shop.close()
	assert_eq(merchant.projection, Camera3D.PROJECTION_PERSPECTIVE)


func test_hint_says_how_to_trade_and_close_on_the_device_used_last() -> void:
	_open(_stock([_entry(FISH)], [_entry(FISH)]))
	_tap(JOY_BUTTON_RIGHT_STICK)
	assert_eq(_shop._hint.text, "A to buy   ·   B to close")
	_shop._sell_tab.pressed.emit()
	assert_eq(_shop._hint.text, "A to sell   ·   B to close")
	_key(KEY_F9)
	assert_eq(_shop._hint.text, "Click an item to sell it   ·   Escape to close")
	await _free_old_rows()


func test_red_is_for_coins_only() -> void:
	for tab: Button in [_shop._buy_tab, _shop._sell_tab]:
		assert_eq(tab.get_theme_stylebox(&"pressed"), MENU_THEME.get_stylebox(&"pressed", &"Button"))
	_open(_stock([_entry(FISH)]))
	_row(0).pressed.emit()
	assert_eq(_box()._yes.get_theme_stylebox(&"normal"), _box()._no.get_theme_stylebox(&"normal"))
	_box()._no.pressed.emit()
	await _free_old_rows()


func test_hud_coins_and_bars_come_back_after_the_shop() -> void:
	var hud: Node = add_child_autofree(preload("res://ui/hud/hud.tscn").instantiate())
	_shop.open(_stock([_entry(FISH)]), "Hana")
	assert_false(hud.get_node(^"Coins").visible)
	assert_false(hud.get_node(^"Margin").visible)
	_shop.close()
	assert_true(hud.get_node(^"Coins").visible)
	assert_true(hud.get_node(^"Margin").visible)
