extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HISAKO := preload("res://characters/npcs/hisako.tscn")
const KAIRI := preload("res://characters/npcs/kairi.tscn")
const WAYPOINT := preload("res://ui/waypoint/waypoint.tscn")
const MAP := preload("res://levels/map/map.tscn")
const QUEST := &"kairis_flower"
const RESCUED := {"active": ["field_work"], "done": ["where_am_i", "seek_the_elder", "lost_kairi"]}
const STORY: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm", "the_seal", "warden", "caged_spirits", "the_summit", "jigoku_no_shima", "the_truth", "lantern_night"]
const LEAD_IN := "Kairi keeps asking about the cliff in the forest, the one with the view of the ocean. She wants to go back. [Why the cliff?]"
const HISAKO_WAITS := "Keep going past the place where you found her, until the trees stop. Please be careful at the edge. [Goodbye]"
const HISAKO_THANKED := "Thank you for bringing our Kairi home. I don't know what we would have done without you. [Goodbye]"
const HISAKO_CONFESSES := "Kazuo and I envied our family and friends. They gave us nothing but love and care, and we felt only hatred. [Goodbye]"
const KAIRI_WAITS := "Mama says I can't go to the cliff anymore. I didn't get to say goodbye to it. [Goodbye]"
const KAIRI_HOME := "You brought me home! Thank you for finding me. [...]"
const KAIRI_CONFESSES := "Papa says everyone here did something bad once. You helped me, so I don't care what you did. [Goodbye]"

var _root: Node3D
var _player: Player
var _hisako: NPC
var _kairi: EscortNPC
var _spot: Node3D


func before_each() -> void:
	Inventory.load_state({})
	Money.set_balance(0)
	Missions.load_state({"active": []})
	_root = Node3D.new()
	add_child_autofree(_root)
	_player = _add(PLAYER_SCENE, Vector3.ZERO)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_hisako = _add(HISAKO, Vector3(20, 0, 0))
	_kairi = _add(KAIRI, Vector3(40, 0, 0))
	_kairi._set_rescued(_kairi.global_position, 0.0)
	var map := MAP.instantiate()
	_spot = map.get_node(^"Forest/KairiCliff/Spot")
	_spot.owner = null
	_spot.get_parent().remove_child(_spot)
	map.free()
	_spot.position = Vector3(0, 0, -1)
	_root.add_child(_spot)
	await wait_process_frames(2)


func after_each() -> void:
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	get_tree().paused = false
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Money.set_balance(0)


func _add(scene: PackedScene, at: Vector3) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.position = at
	_root.add_child(node)
	return node


func _talk(npc: NPC) -> Array[String]:
	npc.start_dialogue(_player)
	npc.begin_talking()
	return _read()


func _pick() -> Array[String]:
	_spot.start_dialogue(_player)
	return _read()


func _read() -> Array[String]:
	var pages: Array[String] = []
	while Dialogue.active:
		pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	return pages


func _popup_texts() -> Array:
	return Missions._popups.map(func(popup: Dictionary) -> String: return popup["text"])


func _reload() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"missions": Missions.save_state(), "bag": Inventory.save_state(), "money": Money.save_state()}))
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Money.load_state({})
	Inventory.load_state(saved["bag"])
	Money.load_state(saved["money"])
	Missions.load_state(saved["missions"])


func _fill_bag() -> void:
	for i in Inventory.capacity():
		assert_true(Inventory.add(&"axe", 1))


func test_the_whole_quest_with_a_reload_at_every_step() -> void:
	Missions.load_state(RESCUED)
	assert_false(_spot.is_interactable(), "just flowers before the quest")
	assert_eq(_talk(_kairi)[0], KAIRI_HOME)
	var offer := _talk(_hisako)
	assert_eq(offer.size(), 3)
	assert_eq(offer[0], LEAD_IN)
	assert_eq(offer[2], "Thank you. Keep going past the place where you found her, until the trees stop. [Goodbye]")
	_reload()
	assert_eq(Missions.step_number(QUEST), 0)
	assert_eq(_talk(_hisako), [HISAKO_WAITS] as Array[String])
	assert_eq(_talk(_kairi), [KAIRI_WAITS] as Array[String])
	assert_true(_spot.is_interactable())
	assert_eq(_pick(), ["White flowers grow right up to the edge. Past them there is only water, as far as you can see. [Pick one]"] as Array[String])
	assert_true("Obtained 1 White Flower" in _popup_texts())
	assert_eq(Inventory.mission_items(), {&"cliff_flower": 1})
	assert_false(_spot.is_interactable(), "one is enough")
	_reload()
	assert_eq(Missions.step_number(QUEST), 1)
	assert_eq(Inventory.count(&"cliff_flower"), 1)
	assert_eq(_talk(_kairi), [
		"You went to my cliff! ...It still smells like the ocean. [...]",
		"Papa says there's nothing out there, only water. I like to look anyway. What if somebody is looking back? [Maybe they are]",
	] as Array[String])
	assert_eq(Inventory.count(&"cliff_flower"), 0)
	assert_eq(_talk(_kairi)[0], KAIRI_HOME, "no longer misses the cliff")
	_reload()
	assert_eq(Missions.step_number(QUEST), 2)
	assert_eq(_talk(_hisako), [
		"She won't let go of it. Did you see her smile? [...]",
		"All those times I scolded her, I could have just gone with her. ...Here, I made too much stew. Eat it while it's warm. [Thank you]",
	] as Array[String])
	_reload()
	assert_true(Missions.is_done(QUEST))
	assert_eq(Inventory.count(&"stew"), 1)
	assert_eq(Money.balance, 60)
	assert_eq(_talk(_hisako), [HISAKO_THANKED] as Array[String])
	assert_eq(Inventory.count(&"stew"), 1, "paid once")
	assert_eq(Missions.active(), [&"field_work"] as Array[StringName])


func test_hisako_offers_it_only_once_kairi_is_home() -> void:
	for step in 3:
		Missions.load_state({"active": ["lost_kairi"], "done": ["where_am_i", "seek_the_elder"], "steps": {"lost_kairi": step}})
		_kairi.rescued = step == 2
		assert_eq(_talk(_hisako), ["We always told Kairi to never go to the forest alone. She always liked the view of the ocean at the edge of the cliff. [Goodbye]"] as Array[String])
		assert_false(QUEST in Missions.active())
	Missions.load_state({"active": ["seek_the_elder"], "done": ["where_am_i"]})
	assert_eq(_talk(_hisako), ["Please talk to my husband. We are worried sick. [Goodbye]"] as Array[String])


func test_it_can_start_and_finish_at_every_later_stage() -> void:
	for i in range(3, STORY.size() + 1):
		var active := STORY.slice(i, i + 1)
		var stage := "after %s" % STORY[i - 1]
		Inventory.load_state({})
		Missions.load_state({"active": active, "done": STORY.slice(0, i)})
		for villager: StringName in [&"hisako", &"kairi"]:
			Missions.hear(villager)
		var main := Missions.tracked()
		assert_eq(_talk(_hisako)[0], LEAD_IN, stage)
		if main != &"":
			assert_eq(Missions.tracked(), main, "%s: the story stays tracked" % stage)
		_pick()
		_talk(_kairi)
		_talk(_hisako)
		assert_true(Missions.is_done(QUEST), stage)
		assert_eq(Inventory.count(&"stew"), 1, stage)
		assert_eq(Missions.tracked(), main, stage)


func test_ignoring_it_never_holds_up_or_hides_the_story() -> void:
	Missions.load_state(RESCUED)
	_talk(_hisako)
	assert_eq(Missions.tracked(), &"field_work")
	Missions.talked_to(&"farmer")
	assert_eq(Missions.tracked(), &"shore_pests", "the next story mission takes over")
	_reload()
	assert_eq(Missions.tracked(), &"shore_pests")
	Missions.track(QUEST)
	assert_eq(Missions.tracked(), QUEST, "until the player picks it")
	for i in 5:
		Missions.defeated(&"akaname")
	Missions.talked_to(&"farmer")
	assert_true(Missions.is_done(&"shore_pests"))
	assert_true(QUEST in Missions.active(), "still there for later")
	assert_eq(Missions.step_number(QUEST), 0)


func test_confessions_come_back_after_the_ending() -> void:
	Missions.load_state({"active": [], "done": STORY})
	assert_eq(_talk(_kairi), [KAIRI_CONFESSES] as Array[String], "never started")
	_talk(_hisako)
	assert_eq(Missions.tracked(), QUEST, "nothing else left to track")
	_pick()
	_talk(_kairi)
	assert_eq(_talk(_kairi), [KAIRI_CONFESSES] as Array[String], "right after the flower")
	_talk(_hisako)
	assert_true(Missions.is_done(QUEST))
	assert_eq(_talk(_kairi), [KAIRI_CONFESSES] as Array[String])
	assert_eq(_talk(_hisako), [HISAKO_CONFESSES] as Array[String])


func test_everyone_but_kairi_apologizes_before_enma() -> void:
	Missions.load_state({"active": ["jigoku_no_shima"], "done": STORY.slice(0, 14)})
	_talk(_hisako)
	assert_eq(_talk(_hisako), ["I'm sorry... We should have told you the truth from the start. [Goodbye]"] as Array[String])
	assert_eq(_talk(_kairi), ["Why is everyone so sad today? Did something bad happen to you? [Goodbye]"] as Array[String])


func test_a_full_bag_still_takes_the_flower_but_waits_for_the_stew() -> void:
	Missions.load_state(RESCUED)
	_talk(_hisako)
	_fill_bag()
	_pick()
	assert_eq(Inventory.count(&"cliff_flower"), 1)
	_talk(_kairi)
	Missions._popups.clear()
	_talk(_hisako)
	assert_eq(_popup_texts(), ["Your inventory is full. Make room for the Stew, then come back."])
	assert_eq(Missions.step_number(QUEST), 2)
	assert_true(QUEST in Missions.active())
	assert_eq(Money.balance, 0)
	Inventory.remove(&"axe", 1)
	_talk(_hisako)
	assert_true(Missions.is_done(QUEST))
	assert_eq(Inventory.count(&"stew"), 1)
	assert_eq(Money.balance, 60)


func test_waypoint_leads_through_every_step() -> void:
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	Missions.load_state({"active": ["kairis_flower"], "done": STORY})
	for goal: Node3D in [_spot, _kairi, _hisako]:
		await wait_process_frames(2)
		assert_eq(waypoint.target(), goal)
		Missions.talked_to(Missions.current_step(QUEST).target)
	Missions._popups.clear()
	await wait_process_frames(2)
	assert_null(waypoint.target())


func test_prompt_and_key_pick_the_flower() -> void:
	Missions.load_state({"active": ["kairis_flower"], "done": STORY})
	await wait_physics_frames(5)
	_player.get_node(^"InteractionArea")._update_prompt()
	assert_true(Dialogue.prompt_panel.visible)
	assert_string_contains(Dialogue.prompt_label.text, "to pick a flower")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	get_viewport().push_input(press)
	assert_true(Dialogue.active)
	_read()
	Missions._popups.clear()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not Dialogue.prompt_panel.visible, 1.0), "prompt gone once picked")
	assert_eq(Missions.step_number(QUEST), 1)
