extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HUD := preload("res://ui/hud/hud.tscn")

var _root: Node3D
var _player: Player
var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_root.add_child(body)
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)
	_player.set_checkpoint(Vector3.ZERO)
	_player.camera.make_current()


func after_each() -> void:
	if Dialogue.active:
		Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	get_tree().paused = false
	Missions.load_state({"active": []})


func _moment() -> QuestMoment:
	return Missions._moment


func _title() -> String:
	return "%s|%s" % [_moment()._title.text, _moment()._heading.text]


func _shown(what: String, seconds: float = 12.0) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return _moment().visible and _title() == what, seconds)


func test_two_quests_at_once_show_in_order_without_pausing() -> void:
	Missions.load_state({"active": ["shore_pests", "smithing_cube"], "steps": {"smithing_cube": 1}})
	Missions._finish(&"broken_twig")
	Missions._finish(&"smithing_cube")
	assert_true(await _shown("New Mission|Splinter"))
	assert_eq(_moment()._note_label.text, "Finished: Broken Twig", "a small quest ends on the card of the next")
	assert_false(get_tree().paused, "the game runs on")
	assert_true(await _shown("Mission Complete|Find Tetsu's Smithing Cube"))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not Missions.has_popups(), 12.0), "it leaves by itself")
	assert_false(_moment().visible)


func test_a_menu_a_talk_and_death_hold_the_moment() -> void:
	Missions._finish(&"the_seal")
	assert_true(await _shown("Mission Complete|The Sealed Cave"))
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(_moment().visible, "hidden behind a menu")
	var at := _moment()._tween.get_total_elapsed_time()
	await get_tree().create_timer(0.3).timeout
	assert_eq(_moment()._tween.get_total_elapsed_time(), at, "and waits")
	get_tree().paused = false
	assert_true(await _shown("Mission Complete|The Sealed Cave", 1.0))
	_player.stats.take_damage(99999.0)
	await wait_process_frames(3)
	assert_false(_moment().visible, "hidden while dead")
	assert_true(Missions.has_popups())
	assert_true(await _shown("Mission Complete|The Sealed Cave", _player.death_linger + 4.0), "goes on after waking")
	assert_true(await _shown("Mission Complete|Warden of the Gate"), "no New Mission for one that is over")


func test_an_obtained_box_goes_first_but_the_halo_note_waits() -> void:
	Missions._finish(&"the_truth")
	assert_eq(Inventory.count(&"halo"), 1)
	assert_true(await _shown("Mission Complete|The Truth"))
	assert_false(Missions.is_box_next(), "the note keeps its turn, so talking stays possible")
	Missions.obtained(Items.get_item(&"stew"))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 0.5), "a find shows at once")
	assert_true(_moment().is_showing())
	Dialogue._choose(0)
	assert_true(await _shown("Mission Complete|The Truth", 1.0), "then the moment goes on")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 12.0))
	assert_eq(Dialogue.text_label.text, Missions.get_mission(&"the_truth").complete_notice)


func test_a_save_keeps_an_unread_note_and_a_load_ends_the_moment() -> void:
	Missions._finish(&"the_truth")
	assert_true(await _shown("Mission Complete|The Truth"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Missions.save_state()))
	Missions.load_state(saved)
	assert_false(_moment().is_showing())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 2.0))
	assert_eq(Dialogue.text_label.text, Missions.get_mission(&"the_truth").complete_notice)


func test_coins_wait_for_the_moment_then_all_arrive() -> void:
	var hud := HUD.instantiate()
	_root.add_child(hud)
	Money.load_state({"balance": 100})
	Missions._finish(&"warden")
	assert_eq(Money.balance, 300, "paid at once")
	assert_true(await _shown("Mission Complete|Warden of the Gate"))
	var counter := hud.get_node(^"Coins")
	await wait_seconds(0.5)
	assert_eq(counter.shown_balance(), 100, "still on the way")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return counter.shown_balance() == 300, 4.0))


func test_a_finished_step_shows_the_next_objective() -> void:
	Missions.load_state({"active": ["find_joen"]})
	Missions._next_step(&"find_joen")
	var wanted := Missions.step_text(&"find_joen", 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _moment().visible and _moment()._title.text == wanted, 2.0))
	assert_false(Missions.has_popups())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _moment().is_showing(), 5.0))


func test_what_a_boss_leaves_is_on_his_card() -> void:
	Missions.load_state({"active": ["warden"]})
	var seal := Items.get_item(&"gate_seal")
	assert_false(Missions.add_spoils(&"mezu", seal, 75), "he ends nothing")
	assert_true(Missions.add_spoils(&"gozu", seal, 100))
	Missions.defeated(&"gozu")
	assert_eq(Missions._popups.map(func(popup: Dictionary) -> String: return popup["heading"]), ["Warden of the Gate", "Free the Spirits"])
	assert_eq(Missions._popups[0]["items"], [seal] as Array[ItemData])
	assert_eq(Missions._popups[0]["note"], "Received: 300 coins")
	assert_true(Missions._spoils.is_empty())


func test_a_quest_over_before_its_card_leaves_only_the_end_and_its_items() -> void:
	Missions.start(&"sticky_situation")
	Missions._next_step(&"sticky_situation")
	assert_true(Missions.is_done(&"sticky_situation"), "no Cedar stands here")
	assert_eq(Missions._popups[0]["speaker"], "Mission Complete")
	assert_eq(Missions._popups[0]["heading"], "Sticky Situation")
	assert_eq((Missions._popups[0]["items"] as Array).map(func(item: ItemData) -> StringName: return item.id), [&"tree_sap"])


func test_every_new_mission_leaves_by_itself() -> void:
	for id: StringName in [&"where_am_i", &"lost_kairi", &"smithing_cube", &"caged_spirits"]:
		Missions.load_state({"active": [], "done": ["x"]})
		Inventory.load_state({})
		Missions.start(id)
		assert_eq(Missions._popups.size(), 1, id)
		assert_false(Missions.is_box_next(), id)
		assert_eq((Missions._popups[0]["items"] as Array).size(), Missions.get_mission(id).start_items.size(), "all it gives is on the card")


func test_every_card_stands_in_the_middle() -> void:
	var middle := _moment()._column.get_viewport_rect().size.x / 2.0
	for popup: Dictionary in [
		{"moment": QuestMoment.Kind.COMPLETE, "speaker": "Mission Complete", "heading": "A", "text": "B", "big": true},
		{"moment": QuestMoment.Kind.NEW, "speaker": "New Mission", "heading": "A", "text": "B"},
		{"moment": QuestMoment.Kind.STEP, "speaker": "Talk", "text": ""},
		{"moment": QuestMoment.Kind.COMPLETE, "speaker": "Mission Complete", "heading": "A", "text": "B", "news": "New wares at Mitsu's and Yohei's"},
		{"moment": QuestMoment.Kind.COMPLETE, "speaker": "Mission Complete", "heading": "A", "text": "B", "coins": 300, "items": [Items.get_item(&"gate_seal")], "news": "Genzo's shop is open   \u00b7   New wares at Mitsu's and Yohei's"},
		{"moment": QuestMoment.Kind.NEW, "speaker": "New Mission", "heading": "A", "text": "B"},
		{"moment": QuestMoment.Kind.COMPLETE, "speaker": "Mission Complete", "heading": "A", "text": "B"},
	]:
		_moment().play(popup)
		await wait_process_frames(3)
		assert_almost_eq(_moment()._column.get_global_rect().get_center().x, middle, 1.0, popup["speaker"])
	_moment().stop()


func test_a_small_quest_that_nothing_follows_has_no_empty_card() -> void:
	Missions.load_state({"active": ["seek_the_elder"], "done": ["where_am_i"]})
	Missions.talked_to(&"kazuo")
	Missions.start(&"lost_kairi")
	assert_true(await _shown("New Mission|Lost in the Forest"), "Kazuo gives his quest in the same talk")
	assert_eq(_moment()._note_label.text, "Finished: Seek the Elder")
	Missions.load_state({"active": ["seek_the_elder"], "done": ["where_am_i", "lost_kairi", "field_work", "shore_pests"]})
	Missions.talked_to(&"kazuo")
	assert_true(Missions.is_done(&"seek_the_elder"))
	assert_false(Missions.has_popups())
	await wait_process_frames(3)
	Missions.start(&"foul_water")
	assert_true(await _shown("New Mission|Foul Water"))
	assert_eq(_moment()._note_label.text, "", "not named on a much later card")
