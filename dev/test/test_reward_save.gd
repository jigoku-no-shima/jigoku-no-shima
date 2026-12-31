extends GutTest

const SLOT := 2
const Fixtures := preload("res://dev/test/fixtures.gd")
const GAKI_PATH := "res://characters/enemies/gaki/gaki.tscn"

var _missions: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Inventory.load_state({})
	Money.set_balance(0)
	Missions.load_state(_missions)


func after_each() -> void:
	get_tree().paused = false
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == Save.GAME_SCENE:
		await _leave_game()


func _wait_for_game() -> Node:
	var entered := func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == Save.GAME_SCENE and not Save.is_loading()
	assert_true(await Fixtures.wait_for(get_tree(), entered, 60), "game scene opened")
	return get_tree().current_scene


func _leave_game() -> void:
	if Dialogue.active:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		get_viewport().push_input(key)
	get_tree().unload_current_scene()
	await get_tree().process_frame


func test_every_placed_enemy_pays_and_rewards_survive_continue() -> void:
	assert_true(Save.start_new_game(SLOT))
	Save.play_opening = false
	await _wait_for_game()
	var enemies := get_tree().get_nodes_in_group(LockOnComponent.GROUP)
	assert_gt(enemies.size(), 0)
	var gaki: Enemy = null
	for enemy: Enemy in enemies:
		if not (enemy is EnmaBoss):
			assert_gt(enemy.coin_reward, 0, String(enemy.name))
		if not (enemy is Boss):
			assert_true(Items.exists(enemy.drop_item_id), String(enemy.name))
		if gaki == null and enemy.scene_file_path == GAKI_PATH:
			gaki = enemy
	var balance := Money.balance
	gaki.drop_chance = 1.0
	gaki.stats.take_damage(gaki.stats.current_health)
	assert_eq(Money.balance, balance + gaki.coin_reward)
	assert_eq(Inventory.count(gaki.drop_item_id), 1)
	var hud := get_tree().get_first_node_in_group(&"hud")
	assert_string_contains(hud.reward_texts()[0], "+1 Gaki Tooth")
	var earned := Money.balance
	var drop := gaki.drop_item_id
	assert_true(Save.save_game())
	await _leave_game()
	assert_true(Save.start_slot(SLOT))
	await _wait_for_game()
	assert_eq(Money.balance, earned)
	assert_eq(Inventory.count(drop), 1)
	assert_eq(get_tree().get_first_node_in_group(&"hud").get_node(^"Coins/Lines/Balance/Value").text, str(earned))
	await _leave_game()
