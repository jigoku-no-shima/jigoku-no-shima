extends GutTest

const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const BOSS := preload("res://characters/enemies/mezu/mezu.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const STOCK := preload("res://shop/stocks/genzo.tres")
const START := 40


func before_each() -> void:
	Inventory.load_state({})
	Money.set_balance(START)


func after_all() -> void:
	Inventory.load_state({})
	Money.set_balance(0)


func _spawn(scene: PackedScene) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	add_child_autofree(enemy)
	return enemy


func _kill(enemy: Enemy, chance: float) -> void:
	enemy.drop_chance = chance
	enemy.stats.take_damage(enemy.stats.current_health)


func _spawn_hud() -> CanvasLayer:
	var hud: CanvasLayer = HUD.instantiate()
	add_child_autofree(hud)
	return hud


func _fill_bag() -> void:
	var slots := []
	for i in Inventory.CAPACITY:
		slots.append({"id": "torch", "count": 1})
	Inventory.load_state({"slots": slots})


func test_kill_pays_coins_and_drop() -> void:
	var enemy := _spawn(GAKI)
	_kill(enemy, 1.0)
	assert_eq(Money.balance, START + enemy.coin_reward)
	assert_eq(Inventory.count(enemy.drop_item_id), 1)


func test_kill_without_drop_pays_only_coins() -> void:
	var enemy := _spawn(AKANAME)
	_kill(enemy, 0.0)
	assert_eq(Money.balance, START + enemy.coin_reward)
	assert_eq(Inventory.count(enemy.drop_item_id), 0)


func test_second_hit_on_dead_enemy_pays_nothing() -> void:
	var enemy := _spawn(GAKI)
	_kill(enemy, 1.0)
	enemy.stats.take_damage(10.0)
	assert_eq(Money.balance, START + enemy.coin_reward)
	assert_eq(Inventory.count(enemy.drop_item_id), 1)


func test_full_bag_loses_drop_keeps_coins_and_says_so() -> void:
	var hud := _spawn_hud()
	var enemy := _spawn(GAKI)
	_fill_bag()
	_kill(enemy, 1.0)
	assert_eq(Money.balance, START + enemy.coin_reward)
	assert_eq(Inventory.count(enemy.drop_item_id), 0)
	assert_string_contains(hud.reward_texts()[0], "Inventory full, lost Gaki Tooth")


func test_hud_shows_the_drop() -> void:
	var hud := _spawn_hud()
	hud.show_reward(2, &"gaki_tooth", true)
	assert_eq(hud.reward_texts(), PackedStringArray(["+1 Gaki Tooth"]))


func test_coins_alone_add_no_reward_line() -> void:
	var hud := _spawn_hud()
	hud.show_reward(3, &"", false)
	assert_eq(hud.reward_texts(), PackedStringArray())


func test_new_reward_goes_on_top_and_pushes_older_down() -> void:
	var hud := _spawn_hud()
	hud.show_reward(0, &"gaki_tooth", true)
	hud.show_reward(0, &"tree_sap", true)
	assert_eq(hud.reward_texts(), PackedStringArray(["+1 Tree Sap", "+1 Gaki Tooth"]))
	var lines: VBoxContainer = hud.get_node(^"Coins/Lines")
	var shown := []
	for line in lines.get_children():
		if line is Label and line.visible:
			shown.append(line.text)
	assert_eq(shown, ["+1 Tree Sap", "+1 Gaki Tooth"], "newest drawn first, under the coin count")


func test_reward_stack_drops_oldest_past_its_cap() -> void:
	var hud := _spawn_hud()
	for i in range(1, hud.MAX_REWARD_LINES + 2):
		hud.say(str(i))
	var texts: PackedStringArray = hud.reward_texts()
	assert_eq(texts.size(), hud.MAX_REWARD_LINES)
	assert_eq(texts[0], str(hud.MAX_REWARD_LINES + 1))
	assert_false("1" in texts, "oldest gone")


func test_each_reward_line_fades_on_its_own() -> void:
	var hud := _spawn_hud()
	hud.say("old")
	await wait_seconds(hud.REWARD_HOLD * 0.6)
	hud.say("new")
	await wait_seconds(hud.REWARD_HOLD * 0.4 + hud.REWARD_FADE + 0.2)
	assert_eq(hud.reward_texts(), PackedStringArray(["new"]), "older one gone, newer still showing")


func test_hud_count_follows_balance() -> void:
	var hud := _spawn_hud()
	var value: Label = hud.get_node(^"Coins/Lines/Balance/Value")
	assert_eq(value.text, str(START))
	Money.add(7, true)
	assert_eq(value.text, str(START), "coins still to count in")
	await wait_until(func() -> bool: return value.text == str(START + 7), 5.0)
	assert_eq(value.text, str(START + 7))


func test_every_enemy_drop_is_real_and_genzo_buys_it() -> void:
	var bought := {}
	for row in STOCK.buy_rows():
		bought[row["item"].id] = row["price"]
	for scene: PackedScene in [GAKI, AKANAME, BOSS]:
		var enemy: Enemy = scene.instantiate()
		assert_gt(enemy.coin_reward, 0, enemy.name)
		assert_true(Items.exists(enemy.drop_item_id), String(enemy.drop_item_id))
		assert_true(bought.has(enemy.drop_item_id), String(enemy.drop_item_id))
		enemy.free()


func test_no_merchant_sells_a_drop() -> void:
	for id: StringName in [&"gaki_tooth", &"akaname_tongue", &"boss_trophy", &"mezu_shackle", &"giant_tongue"]:
		assert_false(Items.get_item(id).buyable, String(id))
		assert_eq(Items.get_item(id).category, ItemData.Category.ENEMY_DROP, String(id))
