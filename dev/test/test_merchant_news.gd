extends GutTest

const SHOP_SCENE := preload("res://shop/shop.tscn")
const YOHEI_SCENE := preload("res://characters/npcs/yohei.tscn")
const MITSU_SCENE := preload("res://characters/npcs/mitsu.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const KAIRI_LAST_STEP := {"active": ["lost_kairi"], "steps": {"lost_kairi": 2}}
const KAIRI_DONE := {"active": ["field_work"], "done": ["lost_kairi"]}
const SPLINTER_DONE := {"active": ["find_joen"], "done": ["lost_kairi", "field_work", "shore_pests", "splinter"]}

var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary
var _yohei: NPC
var _mitsu: NPC
var _shop: Node
var _news: Node


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func after_each() -> void:
	get_tree().paused = false
	_clear_dialogue()
	Missions.load_state({"active": []})


func _clear_dialogue() -> void:
	Dialogue.hide_dialogue()
	for label in Dialogue.option_box.get_children():
		label.free()


func _open_island(missions: Dictionary) -> void:
	Missions.load_state(missions)
	_yohei = add_child_autofree(YOHEI_SCENE.instantiate())
	_mitsu = add_child_autofree(MITSU_SCENE.instantiate())
	_shop = add_child_autofree(SHOP_SCENE.instantiate())
	_news = _shop.get_node("MerchantNews")


func _news_lines() -> Array:
	return Missions._popups.map(func(popup: Dictionary) -> String: return popup.get("news", "")).filter(func(text: String) -> bool: return text != "")


func _marker(npc: NPC) -> Sprite3D:
	return npc.get_node("ShopMarker")


func test_finishing_lost_kairi_announces_yohei_once() -> void:
	_open_island(KAIRI_LAST_STEP)
	await wait_process_frames(2)
	assert_false(_marker(_yohei).visible)
	Missions.talked_to(&"kazuo")
	await wait_process_frames(2)
	assert_true(Missions.is_done(&"lost_kairi"))
	assert_eq(_news_lines(), ["Yohei's shop is open"], "on the card of the mission")
	assert_eq(Missions._popups[0]["heading"], "Lost in the Forest")
	assert_eq(Missions._popups[0]["news"], "Yohei's shop is open", "on the first card, so it comes at once")
	assert_false(Missions.is_box_next(), "no box with OK")
	assert_true(_marker(_yohei).visible)
	assert_false(_marker(_mitsu).visible)
	assert_eq(_news.save_state(), {"unseen": ["yohei"]})
	Missions.changed.emit()
	await wait_process_frames(2)
	assert_eq(_news_lines().size(), 1, "only once")


func test_finishing_splinter_merges_new_wares_and_opens_mitsu() -> void:
	_open_island({"active": ["splinter"], "done": ["lost_kairi"], "steps": {"splinter": 0}})
	Missions.talked_to(&"tetsu")
	await wait_process_frames(2)
	assert_true(Missions.is_done(&"splinter"))
	assert_eq(_news_lines(), ["Mitsu's shop is open   \u00b7   New wares at Yohei's"], "both in one line")
	assert_true(_marker(_yohei).visible)
	assert_true(_marker(_mitsu).visible)


func test_news_without_a_mission_gets_a_small_stroke() -> void:
	Missions.load_state({"active": []})
	Missions.news("Yohei's shop is open")
	assert_eq(Missions._popups.size(), 1)
	assert_eq(Missions._popups[0]["moment"], QuestMoment.Kind.STEP)
	assert_false(Missions.is_box_next())
	Missions._popups.clear()


func test_loading_a_save_with_the_shop_open_announces_nothing() -> void:
	_open_island(KAIRI_LAST_STEP)
	Missions.load_state(KAIRI_DONE)
	_news.load_state({"unseen": ["yohei"]})
	await wait_process_frames(2)
	assert_false(Missions.has_popups())
	assert_true(_marker(_yohei).visible, "unseen kept from the save")
	Missions.changed.emit()
	await wait_process_frames(2)
	assert_false(Missions.has_popups(), "the loaded shop counts as known")


func test_old_save_without_data_shows_no_markers() -> void:
	_open_island(KAIRI_LAST_STEP)
	Missions.load_state(SPLINTER_DONE)
	_news.load_state({})
	await wait_process_frames(2)
	assert_false(Missions.has_popups())
	assert_false(_marker(_yohei).visible)
	assert_false(_marker(_mitsu).visible)
	Missions.changed.emit()
	await wait_process_frames(2)
	assert_false(Missions.has_popups())


func test_opening_the_shop_clears_its_marker_and_the_save_keeps_that() -> void:
	_open_island(KAIRI_DONE)
	_news.load_state({"unseen": ["yohei"]})
	await wait_process_frames(2)
	assert_true(_marker(_yohei).visible)
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	_yohei.start_dialogue(player)
	_yohei.begin_talking()
	assert_true(Dialogue.active)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _marker(_yohei).visible, 1.0), "hidden while talking")
	_clear_dialogue()
	Dialogue.choice_made.emit(0)
	assert_true(_shop.visible)
	_shop.close()
	get_tree().paused = false
	await wait_process_frames(2)
	assert_false(_marker(_yohei).visible)
	var saved: Dictionary = _news.save_state()
	assert_eq(saved, {"unseen": []})
	_news.load_state({"unseen": ["yohei"]})
	await wait_process_frames(2)
	assert_true(_marker(_yohei).visible)
	_news.load_state(saved)
	await wait_process_frames(2)
	assert_false(_marker(_yohei).visible)
