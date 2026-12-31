extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const GAME := preload("res://game.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const WAYPOINT := preload("res://ui/waypoint/waypoint.tscn")
const LANTERNS := preload("res://ui/ending/lantern_stage.gd")
const QUEST := &"lantern_night"
const LANTERN := &"paper_lantern"
const HANGING: Array[String] = ["Cage1", "Cage3", "Cage5", "Cage6"]
const STORY: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests", "foul_water", "sticky_situation", "broken_twig", "splinter", "find_joen", "tetsus_charm", "the_seal", "warden", "caged_spirits", "the_summit", "jigoku_no_shima", "the_truth"]
const CONFESSIONS := {
	&"kazuo": "Hisako and I envied our family and friends. They gave us love and care, and we answered it with hatred.",
	&"hisako": "Kazuo and I envied our family and friends. They gave us nothing but love and care, and we felt only hatred.",
	&"kairi": "Papa says everyone here did something bad once. You helped me, so I don't care what you did.",
	&"fisherman": "Why am I here? ...I ran away from my wife while she was pregnant. I never even met my child.",
	&"farmer": "One winter my storehouse was full, and my neighbors were starving. I told them I had nothing.",
	&"tetsu": "Joen and I were conmen. We'd shake your hand and empty your pockets. Nobody we met ever kept their coin.",
	&"joen": "My brother and I were conmen. We stole from everyone we came across. I guess it all caught up with us.",
	&"yohei": "I sold medicine to the sick. It was only colored water.",
	&"mitsu": "I sold swords to both sides of a war, and I prayed it would never end.",
	&"genzo": "I drank away everything my family had. Then I drank away my family.",
}

const HAND_OVER := 3.5
const OVER_THE_COUNTER := 9.5

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	Missions.load_state({"active": []})


func after_each() -> void:
	Engine.time_scale = 1.0
	Input.action_release(&"ui_cancel")
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	Dialogue.show()
	if is_instance_valid(_root):
		_root.free()
	get_tree().paused = false
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Money.load_state({})


func _state(step: int = 0, heard: Array = [], more: Dictionary = {}) -> Dictionary:
	return {"active": [String(QUEST)], "done": STORY, "steps": {String(QUEST): step}, "heard": {String(QUEST): heard}}.merged(more, true)


func _village() -> Dictionary:
	_root = Node3D.new()
	add_child(_root)
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	var ground := CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	var floor_body := StaticBody3D.new()
	floor_body.add_child(ground)
	_root.add_child(floor_body)
	var people := {}
	for id: StringName in CONFESSIONS:
		var npc: NPC = (load("res://characters/npcs/%s.tscn" % id) as PackedScene).instantiate()
		npc.position = Vector3(4.0 + people.size() * 3.0, 0, 0)
		_root.add_child(npc)
		people[id] = npc
	return people


func _talk(npc: NPC, choice: int = 0) -> Array[String]:
	_player.global_position = npc.global_position + npc.global_basis.z * 0.9
	npc.start_dialogue(_player)
	npc.begin_talking()
	var pages: Array[String] = []
	while Dialogue.active and pages.size() < 12:
		pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(choice)
	if is_instance_valid(npc._hand_over):
		assert_true(npc.is_talking() and _player.is_talking, "%s and the hero are busy, so the box waits" % npc.npc_id)
		assert_true(await _handed_over(npc, OVER_THE_COUNTER if npc._hand_over.COUNTERS.has(npc.npc_id) else HAND_OVER), "%s hands it over in time" % npc.npc_id)
	return pages


func _handed_over(npc: NPC, seconds := HAND_OVER) -> bool:
	Engine.time_scale = 4.0
	for i in int(seconds * 60.0):
		if not npc.is_talking():
			break
		await get_tree().physics_frame
	var free := not npc.is_talking()
	_quiet()
	for i in 90:
		if not is_instance_valid(npc._hand_over):
			break
		await get_tree().process_frame
	Engine.time_scale = 1.0
	return free and not _player.is_talking and not get_tree().paused


func _json(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))


func _quiet() -> void:
	Missions._popups.clear()
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	Missions._moment.stop()


func wait_process_frames_paused(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func test_the_truth_leads_to_it() -> void:
	Missions.load_state({"active": ["the_truth"], "done": STORY.slice(0, -1)})
	Missions.talked_to(&"kazuo")
	assert_eq(Missions.active(), [QUEST] as Array[StringName])
	assert_eq(Missions.tracked(), QUEST)


func test_everyone_says_their_own_words_and_gives_one_lantern() -> void:
	var people := _village()
	await wait_process_frames(2)
	Missions.load_state(_state())
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	await wait_process_frames(2)
	assert_eq(waypoint.target(), people[&"kazuo"], "nearest one who still waits")
	var count := 0
	for id: StringName in people:
		var npc: NPC = people[id]
		var pages := await _talk(npc)
		count += 1
		assert_eq(pages.size(), 2, id)
		assert_eq(pages[0], CONFESSIONS[id] + " [...]")
		assert_string_starts_with(pages[1], npc.everyone_step_line)
		assert_ne(npc.everyone_step_line, "")
		assert_eq(Inventory.count(LANTERN), count)
		if count < people.size():
			assert_eq(Missions.progress(QUEST), count)
			assert_string_ends_with(Missions.step_text(QUEST, 0), "(%d/10)" % count)
			await _talk(npc, 1)
			assert_eq(Missions.progress(QUEST), count, "%s counts once" % id)
			assert_eq(Inventory.count(LANTERN), count)
	assert_eq(Missions.step_number(QUEST), 1)


func _press_the_last_button(npc: NPC) -> void:
	_player.global_position = npc.global_position + npc.global_basis.z * 1.2
	npc.start_dialogue(_player)
	npc.begin_talking()
	for i in 2:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)


func test_a_save_right_after_the_button_keeps_one_lantern() -> void:
	var people := _village()
	await wait_process_frames(2)
	Missions.load_state(_state())
	_press_the_last_button(people[&"tetsu"])
	assert_true(people[&"tetsu"].is_talking(), "still handing it over")
	var missions := _json(Missions.save_state())
	var bag := _json(Inventory.save_state())
	_root.free()
	await wait_process_frames(2)
	Missions.load_state(missions)
	Inventory.load_state(bag)
	assert_eq(Inventory.count(LANTERN), 1)
	assert_eq(Missions.progress(QUEST), 1)
	assert_eq(Missions.waits_for(&"tetsu"), &"", "he never gives a second one")


func test_leaving_in_the_middle_of_a_handover() -> void:
	for seconds: float in [0.1, 0.7, 1.1, 1.8]:
		Missions.load_state(_state())
		Inventory.load_state({})
		var people := _village()
		await wait_process_frames(2)
		_press_the_last_button(people[&"kairi"])
		await get_tree().create_timer(seconds).timeout
		assert_true(is_instance_valid(people[&"kairi"]._hand_over))
		_root.free()
		await wait_process_frames(2)
		assert_eq(Inventory.count(LANTERN), 1, "left after %.1f s" % seconds)
		assert_eq(Missions.progress(QUEST), 1)
		Missions._popups.clear()


func test_dying_in_the_middle_of_a_handover() -> void:
	for seconds: float in [0.1, 0.9, 1.5]:
		Missions.load_state(_state())
		Inventory.load_state({})
		var people := _village()
		var farmer: NPC = people[&"farmer"]
		await wait_process_frames(2)
		_press_the_last_button(farmer)
		await get_tree().create_timer(seconds).timeout
		_player.stats.take_damage(9999.0)
		await wait_process_frames(3)
		assert_false(_player.is_alive())
		assert_false(farmer.is_talking(), "lets go at once after %.1f s" % seconds)
		assert_false(_player.is_talking)
		assert_eq(Inventory.count(LANTERN), 1)
		assert_eq(Missions.progress(QUEST), 1)
		await get_tree().create_timer(0.7).timeout
		assert_false(is_instance_valid(farmer._hand_over), "nothing is left in his hands")
		assert_false(farmer.gestures.hands_full)
		_root.free()
		Missions._popups.clear()
		await wait_process_frames(2)


func test_hands_over_across_counters_and_around_the_anvil() -> void:
	await _open_game(_state())
	var asides := {&"yohei": 0.5, &"mitsu": -0.5}
	for id: StringName in [&"yohei", &"mitsu", &"genzo", &"tetsu"]:
		var npc: NPC = null
		for node: NPC in get_tree().get_nodes_in_group(NPC.GROUP):
			if node.npc_id == id:
				npc = node
		_player.velocity = Vector3.ZERO
		_player.global_position = npc.global_position + npc.global_basis * Vector3(asides.get(id, 0.0), 0.3, 1.45)
		for i in 40:
			await get_tree().physics_frame
			_quiet()
		npc.start_dialogue(_player)
		npc.begin_talking()
		for i in 2:
			Dialogue.hide_dialogue()
			Dialogue.choice_made.emit(0)
		var act: Node3D = npc._hand_over
		assert_eq(act._on_counter, id != &"tetsu", "%s uses the counter" % id)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(act) or act._act == null or not act._act.is_walking(), 1.5))
		assert_false(act._through_air, "%s: both reach it" % id)
		assert_true(await _handed_over(npc, OVER_THE_COUNTER), "%s is done in time" % id)
		assert_true(_player.camera.current)
		assert_true(_player.is_on_floor(), "%s: the hero stands on the ground" % id)
	assert_eq(Inventory.count(LANTERN), 4)


func _wait_or_pause(seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func test_a_hit_or_a_pause_at_a_counter_locks_nobody() -> void:
	for seconds: float in [0.2, 1.2, 2.4, 3.6, 5.0, 6.4]:
		Missions.load_state(_state())
		Inventory.load_state({})
		var people := _village()
		var seller: NPC = people[&"yohei"]
		await wait_process_frames(2)
		_press_the_last_button(seller)
		var over: Node3D = seller._hand_over
		assert_true(over._on_counter)
		await get_tree().create_timer(seconds).timeout
		get_tree().paused = true
		var before: float = over._time
		await _wait_or_pause(0.2)
		assert_eq(over._time, before, "a pause holds it at %.1f s" % seconds)
		get_tree().paused = false
		assert_true(_player.is_talking)
		_player.stats.take_damage(1.0)
		await wait_process_frames(3)
		assert_false(_player.is_talking, "free at once after %.1f s" % seconds)
		assert_false(seller.is_talking())
		assert_eq(Inventory.count(LANTERN), 1)
		await get_tree().create_timer(0.7).timeout
		assert_false(is_instance_valid(over), "nothing is left on the board")
		assert_false(seller.gestures.hands_full)
		_root.free()
		Missions._popups.clear()
		await wait_process_frames(2)


func test_the_lantern_stands_alone_before_the_hero_reaches_for_it() -> void:
	var people := _village()
	await wait_process_frames(2)
	Missions.load_state(_state())
	_press_the_last_button(people[&"yohei"])
	var over: Node3D = people[&"yohei"]._hand_over
	assert_true(await wait_until(func() -> bool: return over._time > over.COUNTER_BACK.y, 8.0), "his hands are back")
	assert_eq(over._act.time, 0.0, "the hero has not moved yet")
	assert_almost_eq(over._lantern.global_position, over._his, Vector3.ONE * 0.01)
	assert_true(await wait_until(func() -> bool: return over._act.time > 0.0, 2.0))
	assert_true(await wait_until(func() -> bool: return over._act.time > 0.8, 4.0))
	assert_almost_eq(over._lantern.global_position, over._his, Vector3.ONE * 0.01, "still where it was put")


func test_open_side_quests_never_hold_a_lantern_back() -> void:
	var people := _village()
	await wait_process_frames(2)
	Missions.load_state(_state())
	assert_eq((await _talk(people[&"hisako"]))[0], CONFESSIONS[&"hisako"] + " [...]", "before her offer")
	assert_false(&"kairis_flower" in Missions.active())
	await _talk(people[&"hisako"])
	assert_true(&"kairis_flower" in Missions.active(), "her offer is next")
	assert_eq((await _talk(people[&"joen"]))[0], CONFESSIONS[&"joen"] + " [...]", "before his offer")
	await _talk(people[&"joen"])
	assert_true(&"smithing_cube" in Missions.active(), "his offer is next")
	Missions.load_state(_state(0, [], {"active": [String(QUEST), "kairis_flower"], "steps": {"kairis_flower": 1}}))
	Inventory.add(&"cliff_flower", 1)
	assert_eq((await _talk(people[&"kairi"]))[0], CONFESSIONS[&"kairi"] + " [...]")
	assert_eq(Inventory.count(&"cliff_flower"), 1, "the flower stays for its own talk")
	assert_eq(Missions.step_number(&"kairis_flower"), 1)
	assert_string_starts_with((await _talk(people[&"kairi"]))[0], "You went to my cliff!")
	assert_eq(Missions.step_number(&"kairis_flower"), 2)
	assert_eq((await _talk(people[&"hisako"]))[0], CONFESSIONS[&"hisako"] + " [...]")
	assert_eq(Missions.step_number(&"kairis_flower"), 2)
	await _talk(people[&"hisako"])
	assert_true(Missions.is_done(&"kairis_flower"))


func test_the_fisherman_in_every_state_of_his_boat() -> void:
	var fisherman: NPC = _village()[&"fisherman"]
	await wait_process_frames(2)
	for step in 6:
		Missions.load_state(_state(0, [], {"active": [String(QUEST), "the_boat"], "steps": {"the_boat": step}}))
		assert_eq((await _talk(fisherman)).size(), 2, "boat step %d" % step)
		assert_eq(Missions.progress(QUEST), 1)
		assert_eq(Missions.step_number(&"the_boat"), step)
	Missions.load_state(_state(0, [], {"done": STORY + ["the_boat"]}))
	assert_string_starts_with((await _talk(fisherman))[0], "I talk to them every morning now")
	assert_eq(Missions.progress(QUEST), 1)
	Missions.load_state(_state())
	await _talk(fisherman)
	await _talk(fisherman)
	assert_false(&"the_boat" in Missions.active(), "waits for the lanterns")
	Missions.load_state({"active": [], "done": STORY + [String(QUEST)]})
	assert_string_starts_with((await _talk(fisherman))[0], "Enma told you how you died.")
	assert_true(&"the_boat" in Missions.active())


func test_old_saves_get_it_and_can_finish_it() -> void:
	var saves := [
		{"active": ["the_truth"], "done": STORY.slice(0, -1)},
		{"active": [], "done": STORY},
		{"active": [], "done": STORY + ["kairis_flower", "smithing_cube", "the_boat"], "steps": {}, "counts": {}, "tracked": ""},
	]
	for step in 3:
		saves.append({"active": ["kairis_flower"], "done": STORY, "steps": {"kairis_flower": step}})
	for step in 2:
		saves.append({"active": ["smithing_cube"], "done": STORY, "steps": {"smithing_cube": step}})
	for step in 6:
		saves.append({"active": ["the_boat"], "done": STORY, "steps": {"the_boat": step}, "tracked": "the_boat"})
	for save: Dictionary in saves:
		Inventory.load_state({})
		Missions.load_state(save)
		if "the_truth" in save["active"]:
			assert_false(QUEST in Missions.active())
			Missions.talked_to(&"kazuo")
		assert_true(QUEST in Missions.active(), str(save))
		for id: StringName in CONFESSIONS:
			Missions.hear(id)
			Missions.load_state(_json(Missions.save_state()))
			Inventory.load_state(_json(Inventory.save_state()))
		assert_eq(Inventory.count(LANTERN), 10)
		for i in 4:
			assert_eq(Missions.progress(QUEST), i)
			Missions.talked_to(&"last_spirit")
			Missions.load_state(_json(Missions.save_state()))
		assert_eq(Missions.current_step(QUEST).target, &"lantern_shore")
		Missions.talked_to(&"lantern_shore")
		assert_true(Missions.is_done(QUEST))
		assert_eq(Inventory.count(LANTERN), 0)
		Missions.load_state(_json(Missions.save_state()))
		assert_false(QUEST in Missions.active(), "never twice")


func test_a_full_bag_loses_no_lantern() -> void:
	var slots := []
	for i in Inventory.CAPACITY:
		slots.append({"id": "sword", "count": 1})
	Inventory.load_state({"slots": slots})
	assert_false(Inventory.can_add(&"torch", 1), "full")
	Missions.load_state(_state())
	var given := 0
	for id: StringName in CONFESSIONS:
		Missions.hear(id)
		given += 1
		assert_eq(Inventory.count(LANTERN), given, id)
		Inventory.load_state(_json(Inventory.save_state()))
		Missions.load_state(_json(Missions.save_state()))
	assert_eq(Missions.current_step(QUEST).target, &"last_spirit")
	assert_eq(Inventory.count(LANTERN), 10)
	assert_eq(Inventory.count(&"sword"), Inventory.CAPACITY, "nothing pushed out")


func test_strange_names_in_a_save_are_left_out() -> void:
	Missions.load_state(_state(0, ["kazuo", "himeko"]))
	assert_eq(Missions.progress(QUEST), 1)
	assert_eq(Missions.waits_for(&"kazuo"), &"")
	assert_eq(Missions.waits_for(&"tetsu"), QUEST)


func _open_game(missions: Dictionary, cages: Dictionary = {}) -> void:
	_root = Node3D.new()
	add_child(_root)
	var game := GAME.instantiate()
	_root.add_child(game)
	Missions.load_state(missions)
	game.get_node(^"Map/Cave/Cages").load_state(cages)
	game.get_node(^"Map/Cave/Gozu").remove_beaten()
	for foe in game.get_node(^"Map/Enemies/Onibi").get_children():
		foe.free()
	_player = game.get_node(^"Map/Player")
	await wait_physics_frames(5)
	_quiet()


func _cages() -> Node3D:
	return _root.get_node(^"Game/Map/Cave/Cages")


func _stand_at_the_hook(cage: Node3D) -> void:
	var hook: Node3D = cage.hook
	_player.velocity = Vector3.ZERO
	_player.global_position = hook.to_global(Vector3(0.0, 0.05, -0.75))
	_player.reset_physics_interpolation()
	for i in 20:
		_player.armature.rotation.y = _player.yaw_toward(hook.global_position)
		_player.spring_arm_pivot.rotation.y = _player.yaw_toward(hook.global_position)
		await get_tree().physics_frame
		_quiet()


func _strike() -> void:
	var press := InputEventAction.new()
	press.action = &"attack"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(2)
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)


func _free(cage: Node3D) -> void:
	await _stand_at_the_hook(cage)
	assert_ne(_player.get_node(^"InteractionArea")._closest_interactable(), cage, "no key to press at %s" % cage.name)
	await _strike()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return cage._opening, 2.0), "a bare fist breaks the hook of %s" % cage.name)
	Engine.time_scale = 5.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return cage.is_open, 6.0), "%s opens" % cage.name)
	Engine.time_scale = 1.0
	assert_eq(_player.stats.current_health, _player.stats.get_stat(StatNames.MAX_HEALTH), "nobody is hurt")
	_quiet()


func test_the_last_four_in_the_real_cave_with_a_death_and_a_load_between() -> void:
	await _open_game(_state(1), {"open": ["Cage2", "Cage4", "Cage7", "Cage8", "Cage9"]})
	Inventory.add(LANTERN, 10)
	for i in 2:
		await _free(_cages().get_node(HANGING[i]))
	assert_eq(Missions.progress(QUEST), 2)
	_player.stats.take_damage(9999.0)
	assert_false(_player.is_alive())
	assert_true(await Fixtures.wake_up(get_tree()), "wakes up")
	await wait_physics_frames(5)
	assert_eq(Missions.progress(QUEST), 2, "dying loses nothing")
	assert_eq(Inventory.count(LANTERN), 10)
	assert_true(_cages().get_node(^"Cage1").is_open)
	var missions := _json(Missions.save_state())
	var cages := _json(_cages().save_state())
	assert_has(cages["open"], "Cage1")
	_root.free()
	await wait_process_frames(2)
	await _open_game(missions, cages)
	for i in 4:
		var cage := _cages().get_node(HANGING[i])
		assert_eq(cage.is_open, i < 2, HANGING[i])
		assert_eq(cage.is_interactable(), i >= 2, HANGING[i])
		assert_eq(is_instance_valid(cage.spirit), i >= 2, HANGING[i])
	for i in [2, 3]:
		await _free(_cages().get_node(HANGING[i]))
	assert_eq(Missions.current_step(QUEST).target, &"lantern_shore")
	var waypoint := _root.get_node(^"Game/Waypoint")
	assert_eq(waypoint.find_target(Missions.current_step(QUEST)), _root.get_node(^"Game/Map/Beach/LanternShore"))


func _door_turn(cage: Node3D) -> float:
	return (cage.get_node(^"Model/hanging_cage_door") as Node3D).rotation_degrees.x


func _depth(cage: Node3D) -> float:
	return -(cage.get_node(^"Model") as Node3D).position.y


func test_a_hanging_cage_falls_and_a_load_shows_it_open() -> void:
	for order: Array in [[3, 1, 0, 2], [2, 3, 1, 0]]:
		var missions := _state(1)
		var cages := {"open": ["Cage2", "Cage4", "Cage7", "Cage8", "Cage9"]}
		var freed: Array[String] = []
		for i: int in order:
			await _open_game(missions, cages)
			for cage_name in HANGING:
				var cage := _cages().get_node(cage_name) as Node3D
				var open := cage_name in freed
				assert_almost_eq(_door_turn(cage), cage.DOOR_OPEN if open else 0.0, 0.01, "%s after loading" % cage_name)
				assert_almost_eq(_depth(cage), cage.drop if open else 0.0, 0.01, cage_name)
				assert_eq(cage.lock.visible, not open, cage_name)
				assert_eq(is_instance_valid(cage.spirit), not open, cage_name)
				assert_eq(cage.hook.is_interactable(), not open, "%s shows its hook" % cage_name)
			await _free(_cages().get_node(HANGING[i]))
			freed.append(HANGING[i])
			missions = _json(Missions.save_state())
			cages = _json(_cages().save_state())
			_root.free()
			await wait_process_frames(2)
		assert_eq(Missions.current_step(QUEST).target, &"lantern_shore")


func test_each_cage_lands_on_the_ground_away_from_its_hook() -> void:
	await _open_game(_state(1))
	for cage_name in HANGING:
		var cage := _cages().get_node(cage_name) as Node3D
		var bottom := cage.to_global(Vector3(0.0, -3.635, 0.0))
		var skip: Array[RID] = [cage.spirit.get_rid(), cage.get_node(^"Body").get_rid()]
		var hit := cage.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(bottom, bottom + Vector3.DOWN * 9.0, 1, skip))
		assert_almost_eq(bottom.y - (hit["position"] as Vector3).y, cage.drop, 0.05, cage_name)
		var away: Vector3 = (cage.hook.global_position - cage.global_position) * Vector3(1.0, 0.0, 1.0)
		assert_gt(away.length(), 2.5, "%s: who strikes the hook stands clear" % cage_name)


func test_quitting_while_a_hanging_cage_opens() -> void:
	for wait: float in [0.1, 0.7, 1.5, 3.0]:
		await _open_game(_state(1))
		var falling := _cages().get_node(^"Cage1")
		falling.break_free(_player)
		await get_tree().create_timer(wait).timeout
		_quiet()
		var missions := _json(Missions.save_state())
		var cages := _json(_cages().save_state())
		_root.free()
		await wait_process_frames(2)
		await _open_game(missions, cages)
		var cage := _cages().get_node(^"Cage1") as Node3D
		assert_almost_eq(_depth(cage), 0.0, 0.01, "hangs again after %s" % wait)
		assert_true(cage.is_interactable())
		assert_true(is_instance_valid(cage.spirit))
		_root.free()
		await wait_process_frames(2)


func test_nobody_is_caught_under_a_falling_cage() -> void:
	await _open_game(_state(1))
	var cage := _cages().get_node(^"Cage1") as Node3D
	_player.global_position = cage.to_global(Vector3(0.0, -3.6 - cage.drop, 0.0))
	_player.reset_physics_interpolation()
	await wait_physics_frames(5)
	cage.break_free(_player)
	await get_tree().create_timer(2.0).timeout
	assert_true(cage.get_node(^"Body/OpenBack").disabled, "not solid around the player")
	assert_eq(_player.stats.current_health, _player.stats.get_stat(StatNames.MAX_HEALTH))
	_player.global_position = cage.to_global(Vector3(0.0, -3.5 - cage.drop, 3.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cage.get_node(^"Body/OpenBack").disabled, 2.0), "solid once he left")


func test_the_hanging_cages_wait_for_their_quest() -> void:
	await _open_game({"active": ["caged_spirits"], "done": STORY.slice(0, 13)})
	for cage_name in HANGING:
		var cage := _cages().get_node(cage_name)
		assert_false(cage.is_interactable(), cage_name)
		await _stand_at_the_hook(cage)
		await _strike()
		await wait_physics_frames(40)
		assert_false(cage._opening, "%s holds before its quest" % cage_name)
	assert_true(_cages().get_node(^"Cage2").is_interactable())
	assert_false(_root.get_node(^"Game/Map/Beach/LanternShore").is_interactable())


func test_the_night_on_the_beach_to_keep_exploring() -> void:
	await _open_game(_state(2))
	Inventory.add(LANTERN, 10)
	var shore := _root.get_node(^"Game/Map/Beach/LanternShore") as Node3D
	var ending := _root.get_node(^"Game/Ending")
	_player.global_position = shore.global_position + Vector3(0, 0, -1.0)
	for i in 30:
		await get_tree().physics_frame
		_quiet()
	assert_eq(_player.get_node(^"InteractionArea")._closest_interactable(), shore)
	assert_true(_asks_for_lanterns(), "asks before")
	var spot := _player.global_position
	var homes := {}
	for npc: NPC in get_tree().get_nodes_in_group(NPC.GROUP):
		homes[npc] = npc.global_transform
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	_player.get_node(^"InteractionArea")._unhandled_input(press)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending._stage != null, 3.0), "starts")
	assert_true(get_tree().paused)
	assert_eq(ending._stage._people.size(), 11, "everyone is there")
	assert_false(Missions.is_done(QUEST), "leaving now keeps the scene for later")
	ending.set_process(false)
	for time in [5.0, 10.0, 14.0, 20.0, 30.0]:
		await _play_with_the_sea(ending._stage, time - 0.4, time)
		assert_almost_eq(ending._stage._camera.global_basis.x.y, 0.0, 0.001, "no tilt at %.0f" % time)
		for person: Dictionary in ending._stage._people:
			if time != 14.0:
				assert_eq(person["wet"], 0.0 if time < 11.0 else 1.0, "%s's lantern at %.0f" % [person["who"], time])
			if time >= 20.0:
				_lies_on_the_water(ending._stage, person, 0.055, "%s at %.0f" % [person["who"], time])
			if time == 20.0:
				assert_gt(time, float(person["starts"]) + person["act"].get_marker_time(&"clasp"), "%s prays" % person["who"])
	await _play_with_the_sea(ending._stage, 36.0, 38.0)
	for i in 4:
		await _play_with_the_sea(ending._stage, 38.0 + i * 0.5, 38.5 + i * 0.5)
		for lantern: Dictionary in ending._stage._others:
			_lies_on_the_water(ending._stage, lantern, 0.055 if lantern["step"] < 0.3 else 0.1, "far one")
	ending.set_process(true)
	await get_tree().process_frame
	Input.action_press(&"ui_cancel")
	Engine.time_scale = 4.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending._screen.visible, 5.0), "a held button skips to the title")
	Input.action_release(&"ui_cancel")
	assert_true(Missions.is_done(QUEST))
	assert_eq(Inventory.count(LANTERN), 0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending._credits.visible, 5.0), "credits follow")
	ending._credits._back_button.pressed.emit()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending._stage == null and not ending._leaving, 5.0), "play goes on")
	Engine.time_scale = 1.0
	assert_almost_eq(_player.global_position.distance_to(spot), 0.0, 0.2)
	for npc: NPC in homes:
		assert_almost_eq(npc.global_position.distance_to(homes[npc].origin), 0.0, 0.3, npc.name)
	assert_true(_player.camera.current)
	assert_false(shore.is_interactable(), "only once")
	for i in 20:
		assert_false(_asks_for_lanterns(), "the prompt is gone at once")
		await get_tree().process_frame
		_quiet()
	var missions := _json(Missions.save_state())
	_root.free()
	await wait_process_frames(2)
	await _open_game(missions)
	_player.global_position = spot
	for i in 30:
		await get_tree().physics_frame
		_quiet()
	assert_false(_asks_for_lanterns(), "and after a load")


func _asks_for_lanterns() -> bool:
	return Dialogue.prompt_label.is_visible_in_tree() and "lanterns" in Dialogue.prompt_label.text


func _play_with_the_sea(stage: Node3D, from: float, to: float) -> void:
	var began: float = stage._sea._clock
	var time := from
	while time < to:
		await get_tree().process_frame
		time = minf(from + stage._sea._clock - began, to)
		stage.show_at(time)


func _lies_on_the_water(stage: Node3D, lantern: Dictionary, slack: float, who: String) -> void:
	var at: Vector3 = lantern["root"].global_position
	var lies := maxf(stage._ground(at).y, stage._sea.surface(at))
	if absf(at.y - lies) > slack:
		fail_test("%s hangs %.3f m off the water" % [who, at.y - lies])


func test_the_chain_bends_round_him_and_springs_back() -> void:
	await _open_game(_state(1))
	var cage := _cages().get_node(^"Cage1") as Node3D
	var way: Vector3 = (cage.global_position - cage.hook.global_position) * Vector3(1.0, 0.0, 1.0)
	_player.set_physics_process(false)
	_player.global_position = cage.hook.global_position + way.normalized() * 0.9 + Vector3.UP * 1.0 + way.normalized().cross(Vector3.UP) * 0.15
	await wait_physics_frames(5)
	assert_gt(cage._widest(), 0.05, "pushed aside")
	assert_lt(cage._widest(), 0.6)
	_player.global_position += Vector3.UP * 30.0
	await wait_physics_frames(150)
	assert_lt(cage._widest(), 0.03, "taut again")


func test_the_fallen_door_is_solid_once_he_is_off_it() -> void:
	await _open_game(_state(1))
	var cage := _cages().get_node(^"Cage1") as Node3D
	var door := cage.get_node(^"Body/OpenDoor") as CollisionShape3D
	_player.global_position = cage.to_global(Vector3(0.0, -3.5 - cage.drop, 1.6))
	_player.reset_physics_interpolation()
	await wait_physics_frames(5)
	cage.break_free(_player)
	await get_tree().create_timer(2.5).timeout
	assert_true(door.disabled, "not solid around the player")
	_player.global_position = cage.to_global(Vector3(0.0, -3.5 - cage.drop, 3.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not door.disabled, 2.0), "solid once he left")
	assert_true(cage.hook.get_node(^"Chain").disabled, "nothing left where the chain was")
