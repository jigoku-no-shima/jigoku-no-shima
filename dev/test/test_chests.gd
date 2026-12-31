extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MAP := preload("res://levels/map/map.tscn")
const CHEST := preload("res://assets/route/chest.tscn")
const SCRIPT := preload("res://levels/map/islet_chest.gd")
const PLAYER := preload("res://characters/player/character_1.tscn")

var _inventory: Dictionary
var _money: Dictionary
var _missions: Dictionary
var _player: Player


func before_each() -> void:
	_inventory = Inventory.save_state()
	_money = Money.save_state()
	_missions = Missions.save_state()
	Inventory.load_state({})
	Money.set_balance(0)
	Missions.load_state({"active": []})
	Missions._popups.clear()
	Missions.set_process(false)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Missions._popups.clear()
	Missions.set_process(true)
	Missions.load_state(_missions)
	Money.load_state(_money)
	Inventory.load_state(_inventory)


func _placed() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var state := MAP.get_state()
	var blank := SCRIPT.new()
	for i in state.get_node_count():
		var values := {}
		for k in state.get_node_property_count(i):
			values[state.get_node_property_name(i, k)] = state.get_node_property_value(i, k)
		if values.get(&"script") != SCRIPT:
			continue
		for key: StringName in [&"save_id", &"coins", &"item_id", &"item_count"]:
			values[key] = values.get(key, blank.get(key))
		values[&"path"] = str(state.get_node_path(i))
		found.append(values)
	blank.free()
	return found


func _shared(ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return id == "" or ids.count(id) > 1 or is_instance_valid(Save._systems.get(id)))


func _chest(coins: int, item := &"", count := 1, id := "test_chest") -> Node3D:
	var chest := CHEST.instantiate()
	chest.set_script(SCRIPT)
	chest.save_id = id
	chest.coins = coins
	chest.item_id = item
	chest.item_count = count
	add_child_autofree(chest)
	return chest


func _open(chest: Node3D) -> void:
	chest.start_dialogue(_player)
	assert_false(chest.is_interactable(), "not twice")
	await wait_for_signal(chest.get_node("Opening").finished, 3.0)


func _texts() -> Array:
	return Missions._popups.map(func(popup: Dictionary) -> String: return popup.text)


func test_no_two_chests_on_the_map_share_a_save_name() -> void:
	var placed := _placed()
	assert_eq(_shared(placed.map(func(chest: Dictionary) -> String: return chest[&"save_id"])), [], "every chest needs its own save_id")
	assert_eq(_shared(["a", "b", "a", ""]), ["a", "a", ""], "the check itself works")
	assert_eq(_shared(["money"]), ["money"], "nor another system's name")
	var islet := placed.filter(func(chest: Dictionary) -> bool: return chest[&"path"].ends_with("Islets/Middle/Chest"))
	assert_eq(islet.size(), 1)
	assert_eq(islet[0][&"save_id"], "islet_chest", "players have saves with this name")
	assert_eq(islet[0][&"coins"], 150)
	for chest in placed:
		var item: StringName = chest[&"item_id"]
		assert_true(chest[&"coins"] > 0 or item != &"", "%s holds something" % chest[&"path"])
		assert_true(item == &"" or Items._by_id.has(item), "%s holds a real item" % chest[&"path"])
		assert_ne(item, &"frog_hat", "it clears the thorn wall")


func test_a_shared_save_name_logs_an_error() -> void:
	_chest(10)
	_chest(10)
	assert_push_error("duplicate id 'test_chest'")


func test_coins_come_once_and_only_when_it_opens() -> void:
	var chest := _chest(40)
	assert_true(chest.get_node("Model/chest_treasure").visible)
	chest.start_dialogue(_player)
	await wait_seconds(0.5)
	assert_eq(Money.balance, 0)
	assert_eq(chest.save_state(), {"taken": false}, "a save before the coins has neither")
	await wait_for_signal(chest.get_node("Opening").poured, 2.0)
	assert_eq(Money.balance, 40)
	assert_eq(chest.save_state(), {"taken": true}, "a save after the coins has both")
	assert_eq(_texts(), [], "the words wait for the end")
	await wait_for_signal(chest.get_node("Opening").finished, 2.0)
	assert_eq(_texts(), ["Obtained 40 coins"])
	assert_false(chest.is_interactable())
	assert_eq(Money.balance, 40)
	await wait_seconds(0.3)
	assert_almost_eq(chest.get_node("Model/chest_lid").rotation_degrees.x, -100.0, 0.5)
	assert_false(chest.get_node("Model/chest_rope_l").visible)


func test_the_whole_opening_takes_about_two_seconds() -> void:
	var chest := _chest(40)
	var start := Time.get_ticks_msec()
	await _open(chest)
	assert_between((Time.get_ticks_msec() - start) / 1000.0, 1.6, 2.6)


func test_an_item_chest_gives_the_item_and_no_coins() -> void:
	var chest := _chest(0, &"sushi", 2)
	assert_false(chest.get_node("Model/chest_treasure").visible, "no gold left in it")
	await _open(chest)
	assert_eq(Inventory.count(&"sushi"), 2)
	assert_eq(Money.balance, 0)
	assert_eq(_texts(), ["Obtained 2 Sushi"])


func test_coins_and_an_item_together() -> void:
	await _open(_chest(25, &"monk_hood"))
	assert_eq(Money.balance, 25)
	assert_eq(Inventory.count(&"monk_hood"), 1)
	assert_eq(_texts(), ["Obtained 25 coins", "Obtained 1 Monk Hood"])
	var coins: Dictionary = Missions._popups[0]["item"]
	assert_eq(coins["name"], "25 Coins")
	assert_eq(coins["color"], Color.WHITE)
	var hood: Dictionary = Missions._popups[1]["item"]
	assert_eq(hood["name"], "Monk Hood")
	assert_eq(hood["icon"], Items.get_item(&"monk_hood").icon)


func test_a_full_bag_leaves_it_closed() -> void:
	var chest := _chest(25, &"monk_hood")
	assert_true(Inventory.add(&"axe", Inventory.capacity()))
	chest.start_dialogue(_player)
	assert_eq(_texts(), ["Your inventory is full. Make room for the Monk Hood, then come back."])
	await wait_seconds(1.2)
	assert_eq(chest.get_node("Model/chest_lid").rotation.x, 0.0)
	assert_true(chest.is_interactable())
	assert_eq(chest.save_state(), {"taken": false})
	assert_eq(Money.balance, 0)
	Inventory.remove(&"axe", 1)
	await _open(chest)
	assert_eq(Inventory.count(&"monk_hood"), 1)
	assert_eq(Money.balance, 25)


func test_a_bag_that_fills_while_it_opens_loses_nothing() -> void:
	var chest := _chest(25, &"stew")
	chest.start_dialogue(_player)
	assert_true(Inventory.add(&"axe", Inventory.capacity()))
	await wait_seconds(2.4)
	assert_eq(_texts(), ["Your inventory is full. Make room for the Stew, then come back."])
	assert_almost_eq(chest.get_node("Model/chest_lid").rotation.x, 0.0, 0.01, "shut again")
	assert_true(chest.is_interactable())
	assert_eq(Money.balance, 0)
	assert_eq(chest.save_state(), {"taken": false})
	Inventory.remove(&"axe", 1)
	await _open(chest)
	assert_eq(Inventory.count(&"stew"), 1)
	assert_eq(Money.balance, 25)


func test_an_opened_chest_loads_open_without_a_replay() -> void:
	var chest := _chest(40)
	watch_signals(chest.get_node("Opening"))
	chest.load_state({"taken": true})
	assert_almost_eq(chest.get_node("Model/chest_lid").rotation_degrees.x, -100.0, 0.1)
	for part in ["Model/chest_rope_l", "Model/chest_rope_r", "Model/chest_lid/chest_charm"]:
		assert_false(chest.get_node(part).visible, part)
	await wait_seconds(0.3)
	assert_signal_not_emitted(chest.get_node("Opening"), "poured")
	assert_false(chest.is_interactable())
	assert_eq(Money.balance, 0)


func test_leaving_while_it_opens_pays_nothing() -> void:
	var chest := _chest(40)
	chest.start_dialogue(_player)
	await wait_seconds(0.4)
	chest.free()
	await wait_seconds(1.0)
	assert_eq(Money.balance, 0)


func _hurts() -> bool:
	var before := _player.stats.current_health
	_player.hurtbox.take_hit(1.0, Vector3.ZERO, true)
	return _player.stats.current_health < before


func _act() -> HandAct:
	for child in _player.get_children():
		if child is HandAct:
			return child
	return null


func test_nothing_hurts_him_while_he_opens_it_and_all_hurts_after() -> void:
	assert_true(_hurts())
	var chest := _chest(40)
	chest.start_dialogue(_player)
	while is_instance_valid(_act()) and _act()._part != HandAct.Part.OVER:
		assert_false(_hurts())
		await wait_physics_frames(6)
	await wait_seconds(0.4)
	assert_true(_hurts(), "after the whole opening")
	for way in 3:
		var other := _chest(40, &"", 1, "test_chest_%d" % way)
		other.start_dialogue(_player)
		await wait_seconds(0.3)
		assert_false(_hurts())
		match way:
			0:
				_act().stop()
			1:
				other.free()
				_act().free()
			2:
				HandAct.quick(_player, &"give", _player.global_position)
		await wait_seconds(0.4)
		assert_true(_hurts(), "cut short, way %d" % way)
