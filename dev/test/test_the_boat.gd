extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SLOT := 2
const QUEST := &"the_boat"
const STORY: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "sticky_situation", "broken_twig", "splinter", "find_joen", "the_seal", "warden", "the_summit", "jigoku_no_shima", "the_truth", "lantern_night"]
const LATER: Array[String] = ["shore_pests", "tetsus_charm", "caged_spirits", "kairis_flower"]
const BEATEN: Array[String] = ["Map/Pass/Mezu", "Map/Cave/Gozu", "Map/Summit/Enma"]
const V1_NPCS := {"Map/Village/NPCs/Fisherman": {"heard_conversation": false, "received_item": false}}
const BEACH := Vector3(203, 1.0, 470)
const TOP := Vector3(427, 9.6, 378)
const HOME := Vector3(195.3, 0.8, 471.5)
const CONFESSION := "Why am I here? ...I ran away from my wife while she was pregnant. I never even met my child."
const WAITING := "Take your time. I've waited this long. [Goodbye]"
const AFTER := "I talk to them every morning now, facing the water. It isn't much. But it's a start. [Goodbye]"

var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Save._slot = 0
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func after_each() -> void:
	await _close_talks()
	get_tree().paused = false
	if _in_game():
		get_tree().unload_current_scene()
		await wait_process_frames(1)
	Save.delete_slot(SLOT)


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _node(path: String) -> Node3D:
	return get_tree().current_scene.get_node("Map/" + path)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _fisherman() -> NPC:
	return _node("Village/NPCs/Fisherman") as NPC


func _write(done: Array, active := {}, items := {}, at := BEACH) -> void:
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify({"saved_at": 1797760295, "version": 1, "systems": {
		"missions": {"active": active.keys(), "done": done, "steps": active, "retrying": [], "tracked": ""},
		"inventory": {"equipped": {}, "mission": items, "slots": []},
		"money": {"balance": 10},
		"player": {"checkpoint": null, "equipped": [], "facing": [0, 0, 0], "health": 100.0, "position": [at.x, at.y, at.z], "stamina": 100.0},
		"world": {"beaten": BEATEN, "gone": [], "items": {}, "npcs": V1_NPCS},
	}}))
	file.close()


func _load_slot() -> void:
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game opened")
	await _close_talks()
	await wait_physics_frames(5)


func _reload() -> void:
	assert_true(Save.save_game())
	get_tree().unload_current_scene()
	await wait_process_frames(2)
	await _load_slot()


func _at_step(step: int, items := {}, at := BEACH) -> void:
	_write(STORY + LATER, {"the_boat": step}, items, at)
	await _load_slot()


func _close_talks() -> Array[String]:
	var pages: Array[String] = []
	var calm := [0]
	await Fixtures.wait_for(get_tree(), func() -> bool:
		calm[0] += 1
		if Dialogue.active:
			calm[0] = 0
			pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
			Fixtures.close_popup()
		elif Missions._moment.visible and Missions.is_moment_showing():
			calm[0] = 0
			pages.append(Fixtures.popup_kind())
			for item in Missions._moment._items.get_children():
				pages.append((item.get_child(1) as Label).text)
			Fixtures.close_popup()
		return calm[0] > 4 and not Missions.has_popups(), 5.0)
	return pages


func _go(to: Vector3) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _player().is_talking, 3.0), "his hands are free")
	_player().velocity = Vector3.ZERO
	_player().global_position = to
	await wait_physics_frames(8)


func _press_interact() -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	get_viewport().push_input(press)


func _use() -> Array[String]:
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _player().is_talking, 5.0), "the lantern is handed over")
	_press_interact()
	await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 1.5)
	return await _close_talks()


func _sail() -> void:
	_press_interact()
	await wait_seconds(1.2)


func _to_fisherman() -> void:
	await _go(_fisherman().global_position + _fisherman().global_basis.z * 0.9 + Vector3.UP * 0.3)


func _waypoint() -> Node3D:
	var waypoint := get_tree().current_scene.get_node("Waypoint")
	return waypoint.find_target(Missions.current_step(QUEST))


func _die_as_it_sails() -> void:
	await _go(_node("Beach/BoatLanding").global_position)
	_press_interact()
	assert_false(_node("Beach/FishingBoat").is_interactable(), "one trip at a time")
	_player().stats.take_damage(9999.0)
	await wait_seconds(1.2)
	assert_eq(Missions.step_number(QUEST), 2, "the trip is off")
	assert_lt(_player().global_position.x, 300.0)
	assert_lt(_fisherman().global_position.distance_to(HOME), 0.5)
	assert_true(_node("Beach/FishingBoat").is_interactable())


func _die_there() -> void:
	var player := _player()
	player.stats.take_damage(9999.0)
	assert_true(await wait_until(func() -> bool: return player.is_alive() and player.global_position.distance_to(player.respawn_position()) < 2.0, 12.0), "back at the respawn point")
	assert_true(await Fixtures.wake_up(get_tree()), "woke up")
	assert_eq(Missions.step_number(QUEST), 4)
	assert_eq(Inventory.count(&"toy_boat"), 1)
	assert_gt(_fisherman().global_position.distance_to(HOME), 100.0, "he waits on the islet")
	await _go(_node("Beach/BoatLanding").global_position)
	await _sail()
	assert_lt(player.global_position.distance_to(_node("Islets/Middle/BoatLanding").global_position), 1.0)
	assert_eq(Missions.step_number(QUEST), 4)


func _fall_in_the_sea() -> void:
	var player := _player()
	await _go(Vector3(449, -0.2, 376))
	assert_true(await wait_until(func() -> bool: return player.global_position.distance_to(player.respawn_position()) < 2.0, 3.0))
	assert_eq(Missions.step_number(QUEST), 5)
	assert_true(_node("Beach/FishingBoat").is_interactable())


func test_the_whole_quest() -> void:
	_write(STORY + LATER)
	await _load_slot()
	assert_false(_node("Beach/FishingBoat").is_interactable(), "his boat stays put before the quest")
	assert_false(_node("Beach/Wreck/Spot").is_interactable())
	await _to_fisherman()
	var pages := await _use()
	assert_string_starts_with(pages[0], "Enma told you how you died.")
	assert_string_ends_with(pages[0], "Could you bring me a piece? [I'll get it]")
	assert_string_starts_with(pages[1], "Thank you. There's something")
	assert_eq(Missions.step_number(QUEST), 0)
	assert_eq(await _use(), [WAITING] as Array[String])
	assert_eq(_waypoint(), _node("Beach/Wreck/Spot"))
	await _go(Vector3(171.2, 1.3, 470.6))
	pages = await _use()
	assert_eq(pages, ["The boat you drowned in. One of the planks is loose. [Take it]", "Obtained 1 Boat Plank [OK]"] as Array[String])
	assert_eq(Inventory.count(&"wreck_plank"), 1)
	assert_false(_node("Beach/Wreck/Spot").is_interactable(), "one plank is enough")
	assert_eq(_waypoint(), _fisherman())
	await _to_fisherman()
	pages = await _use()
	assert_eq(pages.size(), 2)
	assert_string_ends_with(pages[1], "Will you come with me? [Let's go]")
	assert_eq(Inventory.count(&"wreck_plank"), 0)
	assert_eq(_waypoint(), _node("Beach/FishingBoat"))
	assert_lt(_fisherman().global_position.distance_to(HOME), 1.0, "he waits at home")
	await _go(_node("Beach/BoatLanding").global_position)
	assert_string_contains(Dialogue.prompt_label.text, "to get in the boat")
	assert_true(Dialogue.prompt_panel.visible)
	await _sail()
	assert_lt(_player().global_position.distance_to(_node("Islets/Middle/BoatLanding").global_position), 1.0)
	assert_eq(Missions.step_number(QUEST), 3)
	assert_eq(_waypoint(), _fisherman())
	assert_lt(_fisherman().global_position.distance_to(_node("Islets/Middle/Memorial/FishermanSpot").global_position), 0.3)
	assert_false(_node("Islets/Middle/Memorial/ToyBoat").visible)
	assert_false(_node("Islets/Middle/Memorial/GiftStone/Spot").is_interactable())
	await _to_fisherman()
	pages = await _use()
	assert_string_starts_with(pages[1], "I always turned back at the shore. ...My hands are shaking.")
	assert_string_ends_with(pages[1], "by the stone? [Of course]")
	assert_eq(pages[2], "Obtained 1 Toy Boat [OK]")
	assert_eq(Inventory.count(&"toy_boat"), 1)
	assert_eq(_waypoint(), _node("Islets/Middle/Memorial/GiftStone/Spot"))
	assert_eq(await _use(), [WAITING] as Array[String])
	assert_eq(Inventory.count(&"toy_boat"), 1, "never a second one")
	await _go(Vector3(428.2, 9.4, 380.0))
	pages = await _use()
	assert_eq(pages, ["The stone looks out over the open ocean. There is no name on it. [Leave the toy boat]"] as Array[String])
	assert_eq(Inventory.count(&"toy_boat"), 0)
	assert_true(_node("Islets/Middle/Memorial/ToyBoat").visible)
	await _to_fisherman()
	pages = await _use()
	assert_eq(pages.size(), 5, "three pages, Mission Complete, its reward")
	assert_string_ends_with(pages[0], "I can't sail home and ask them. I've tried every direction, and the sea always brings me back. [...]")
	assert_string_contains(pages[2], "I wove you a hat.")
	assert_eq(pages[4], "Fishing Hat")
	assert_string_ends_with(pages[2], "when you're ready. [Take care]")
	assert_true(Missions.is_done(QUEST))
	assert_eq(Inventory.count(&"fishing_hat"), 1)
	assert_eq(await _use(), [AFTER] as Array[String])
	assert_lt(_fisherman().global_position.distance_to(HOME), 400.0)
	assert_gt(_fisherman().global_position.distance_to(HOME), 100.0, "he stays while the player is there")
	for trip in 2:
		await _go(_node("Islets/Middle/BoatLanding").global_position)
		await _sail()
		assert_lt(_player().global_position.distance_to(_node("Beach/BoatLanding").global_position), 1.0)
		assert_lt(_fisherman().global_position.distance_to(HOME), 0.3, "home again")
		await _sail()
		assert_lt(_player().global_position.distance_to(_node("Islets/Middle/BoatLanding").global_position), 1.0)
		assert_lt(_fisherman().global_position.distance_to(HOME), 0.3, "one of him")
	await _go(HOME + Vector3(1.0, 0.5, 0))
	assert_eq(await _use(), [AFTER] as Array[String])


func test_loading_at_each_step(case: Array = use_parameters([
	[0, {}, false], [1, {"wreck_plank": 1}, false], [2, {}, false], [3, {}, true], [4, {"toy_boat": 1}, true], [5, {}, true],
])) -> void:
	var on_islet: bool = case[2]
	await _at_step(case[0], case[1], TOP if on_islet else BEACH)
	assert_eq(Missions.step_number(QUEST), case[0])
	assert_eq(Inventory.mission_items().size(), case[1].size())
	for id: String in case[1]:
		assert_eq(Inventory.count(StringName(id)), 1, id)
	assert_eq(_node("Islets/Middle/Memorial/ToyBoat").visible, case[0] > 4)
	var stands: Vector3 = _node("Islets/Middle/Memorial/FishermanSpot").global_position if on_islet else HOME
	assert_lt(_fisherman().global_position.distance_to(stands), 0.3)
	assert_lt(_fisherman().home_position.distance_to(stands), 0.3, "and he stays there")
	if on_islet:
		assert_gt(_player().global_position.y, 9.0, "still on the top")
		assert_true(_node("Islets/Middle/FishingBoat").is_interactable(), "a way back")
	assert_not_null(_waypoint())
	match case[0]:
		2:
			await _die_as_it_sails()
		4:
			await _die_there()
		5:
			await _fall_in_the_sea()


func test_saved_on_the_islet_after_the_end() -> void:
	_write(STORY + LATER + ["the_boat"], {}, {}, TOP)
	await _load_slot()
	await _reload()
	assert_true(_node("Islets/Middle/Memorial/ToyBoat").visible)
	assert_true(_node("Islets/Middle/FishingBoat").is_interactable())
	assert_gt(_player().global_position.y, 9.0)
	assert_lt(_fisherman().global_position.distance_to(HOME), 0.3)
	assert_eq(Inventory.count(&"fishing_hat"), 0, "the reward is not given again")


func test_the_hidden_chest_pays_once() -> void:
	_write(STORY + LATER + ["the_boat"], {}, {}, TOP)
	await _load_slot()
	var chest := _node("Islets/Middle/Chest")
	var lid: Node3D = chest.get_node("Model/chest_lid")
	assert_true(chest.is_interactable(), "closed in a save from before it existed")
	assert_almost_eq(lid.rotation.x, 0.0, 0.01)
	assert_false(chest.is_in_group(&"mission_spot"), "no waypoint")
	await _go(Vector3(428.1, 8.7, 363.7))
	assert_string_contains(Dialogue.prompt_label.text, "to open the chest")
	var pad := InputMap.action_get_events(&"interact").filter(func(event: InputEvent) -> bool: return event is InputEventJoypadButton)
	var press: InputEventJoypadButton = pad[0].duplicate()
	press.device = 0
	press.pressed = true
	get_viewport().push_input(press)
	assert_false(chest.is_interactable(), "not twice while it opens")
	await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 4.0)
	assert_eq(await _close_talks(), ["Obtained 150 coins [OK]"] as Array[String])
	assert_eq(Money.balance, 160)
	assert_eq(await _use(), [] as Array[String])
	assert_eq(Money.balance, 160)
	await _reload()
	chest = _node("Islets/Middle/Chest")
	assert_false(chest.is_interactable())
	assert_lt(chest.get_node("Model/chest_lid").rotation.x, -1.5, "still open")
	await _go(Vector3(428.1, 8.7, 363.7))
	assert_eq(await _use(), [] as Array[String])
	assert_eq(Money.balance, 160)


func test_a_finished_v1_0_save_gets_the_offer_after_lantern_night() -> void:
	_write(STORY.slice(0, -1))
	await _load_slot()
	assert_false(QUEST in Missions.active(), "only once he asks")
	assert_lt(_fisherman().global_position.distance_to(HOME), 0.3)
	await _to_fisherman()
	assert_eq((await _use())[0], CONFESSION + " [...]")
	assert_eq(await _use(), [CONFESSION + " [Goodbye]"] as Array[String])
	assert_false(QUEST in Missions.active(), "not before the lanterns")
	Missions.load_state({"active": [], "done": STORY})
	await _close_talks()
	assert_string_starts_with((await _use())[0], "Enma told you how you died.")
	assert_true(QUEST in Missions.active())


func test_he_offers_nothing_before_the_truth() -> void:
	_write(["where_am_i", "seek_the_elder"], {"lost_kairi": 0})
	await _load_slot()
	await _to_fisherman()
	var pages := await _use()
	assert_eq(pages.size(), 1)
	assert_string_starts_with(pages[0], "Kairi has been missing")
	assert_false(QUEST in Missions.active())
	Missions.load_state({"active": [], "done": ["where_am_i", "seek_the_elder", "lost_kairi"] + LATER + ["field_work"]})
	await _close_talks()
	assert_eq(await _use(), ["You look better than the day you washed up. Be careful out there. [Goodbye]"] as Array[String])


func test_a_full_bag_waits_and_a_shrine_trip_sends_him_home() -> void:
	await _at_step(5, {}, TOP)
	assert_true(Inventory.add(&"axe", Inventory.capacity()))
	await _to_fisherman()
	var pages := await _use()
	assert_string_starts_with(pages[-1], "Your inventory is full. Make room for the Fishing Hat")
	assert_false(Missions.is_done(QUEST))
	Inventory.remove(&"axe", 1)
	await _use()
	assert_true(Missions.is_done(QUEST))
	assert_eq(Inventory.count(&"fishing_hat"), 1)
	var shrines := get_tree().get_nodes_in_group(&"shrine")
	assert_eq(shrines.size(), 5)
	_player().pray_at(shrines[1].shrine_id, shrines[1].respawn_spot())
	shrines[0].start_travel(_player())
	var screens := shrines[0].get_children().filter(func(child: Node) -> bool: return child.has_signal(&"chosen"))
	assert_eq(screens.size(), 1)
	screens[0].chosen.emit(shrines[1])
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player().global_position.distance_to(shrines[1].respawn_spot()) < 1.0, 5.0))
	await wait_physics_frames(5)
	assert_lt(_fisherman().global_position.distance_to(HOME), 0.3)
	assert_true(_node("Beach/FishingBoat").is_interactable())
	Missions.load_state({"active": ["find_joen"], "done": ["the_boat"]})
	Missions.talked_to(&"joen")
	assert_true(Missions.is_escort_active())
	assert_false(_node("Beach/FishingBoat").is_interactable(), "not while leading someone home")

func test_every_placed_chest() -> void:
	_write(STORY + LATER + ["the_boat"], {}, {}, TOP)
	await _load_slot()
	var worth := {"Beach": "Obtained 40 coins", "Beach/Headlands/East": "Obtained 2 Sushi", "Forest": "Obtained 60 coins", "Pass": "Obtained 1 Monk Hood", "Cave": "Obtained 100 coins", "Summit": "Obtained 2 Stew", "Islets/Middle": "Obtained 150 coins"}
	for place: String in worth:
		var chest := _node(place + "/Chest")
		assert_true(chest.is_interactable(), place)
		await _go(chest.global_position + chest.global_basis.z * 0.85 + Vector3.UP * 0.3)
		assert_string_contains(Dialogue.prompt_label.text, "to open the chest")
		_press_interact()
		assert_false(chest.is_interactable(), place)
		await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 4.0)
		var pages := await _close_talks()
		assert_true((worth[place] + " [OK]") in pages, "%s said %s" % [place, pages])
	assert_eq(Money.balance, 360)
	await _go(TOP)
	await _reload()
	for place: String in worth:
		var chest := _node(place + "/Chest")
		assert_false(chest.is_interactable(), place)
		assert_lt(chest.get_node("Model/chest_lid").rotation.x, -1.5, place)
	assert_eq(Money.balance, 360)
	assert_eq(Inventory.count(&"sushi"), 2)
	assert_eq(Inventory.count(&"monk_hood"), 1)
	assert_eq(Inventory.count(&"stew"), 2)
