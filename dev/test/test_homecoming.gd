extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const GAME := preload("res://game.tscn")
const BEFORE: Array[String] = ["where_am_i", "seek_the_elder"]
const WHO: Dictionary[StringName, Dictionary] = {
	&"kairi": {"at": "Map/Forest/Kairi", "quest": &"lost_kairi", "to": "Map/Village/NPCs/Kazuo", "next": &"field_work"},
	&"joen": {"at": "Map/Pass/Camp/Joen", "quest": &"find_joen", "to": "Map/Village/NPCs/Tetsu", "next": &"tetsus_charm"},
}
const BOTH: Array[StringName] = [&"kairi", &"joen"]

var _game: Node
var _player: Player


func before_each() -> void:
	Missions.load_state({"active": []})
	_open()


func after_each() -> void:
	_close()
	Missions.load_state({"active": []})
	Inventory.load_state({})


func _open() -> void:
	_game = GAME.instantiate()
	add_child(_game)
	_player = _game.get_node(^"Map/Player")


func _close() -> void:
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		if link["callable"].get_object() == Missions or link["callable"].get_object() is NPC:
			Dialogue.choice_made.disconnect(link["callable"])
	_game.free()
	get_tree().paused = false


func _friend(id: StringName) -> EscortNPC:
	return _game.get_node(NodePath(WHO[id]["at"] as String))


func _relative(id: StringName) -> NPC:
	return _game.get_node(NodePath(WHO[id]["to"] as String))


func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return done.call()


func _lead(id: StringName) -> EscortNPC:
	var quest: StringName = WHO[id]["quest"]
	Missions.load_state({"active": [String(quest)], "done": BEFORE})
	Missions._step[quest] = 1
	Missions.changed.emit()
	return _friend(id)


func _arrive(id: StringName) -> EscortNPC:
	var friend := _lead(id)
	var home := friend.rescued_spot.global_position
	_player.global_position = home + friend.rescued_spot.global_basis.z * 5.0 + Vector3.UP * 0.5
	friend.place_at(home + friend.rescued_spot.global_basis.z * 3.0)
	Missions.escort_arrived(friend.npc_id, StringName(Missions.current_step(WHO[id]["quest"]).destination))
	return friend


func _step(id: StringName) -> int:
	return Missions.step_number(WHO[id]["quest"])


func _read_on() -> void:
	for i in 8:
		if not Dialogue.active:
			return
		Dialogue._choose(0)
		await _frames(2)


func _talk_opens(id: StringName, seconds: float = 20.0) -> bool:
	return await _until(func() -> bool: return Dialogue.active and _relative(id).is_talking(), seconds)


func _finishes(id: StringName) -> void:
	assert_true(await _talk_opens(id), "the talk opens by itself")
	assert_false(_cutscene().is_playing())
	await _read_on()
	assert_true(Missions.is_done(WHO[id]["quest"]), "quest done")
	assert_true(WHO[id]["next"] in Missions.active(), "next one begun")
	await _frames(3)
	assert_false(get_tree().paused)
	assert_false(_player.is_talking)
	assert_true(_friend(id).rescued)
	assert_lt(_friend(id).horizontal_distance_to(_friend(id).rescued_spot.global_position), 0.6)


func _finishes_by_hand(id: StringName) -> void:
	Missions._popups.clear()
	_player.global_position = _relative(id).global_position + _friend(id).rescued_spot.global_basis.z * 1.6 + Vector3.UP * 0.2
	await _frames(5)
	assert_eq(_step(id), 2)
	_relative(id).start_dialogue(_player)
	assert_true(await _talk_opens(id, 3.0), "can be talked to")
	await _read_on()
	assert_true(Missions.is_done(WHO[id]["quest"]))


func test_coming_home_plays_and_talks_by_itself(id: StringName = use_parameters(BOTH)) -> void:
	_arrive(id)
	assert_true(await _until(func() -> bool: return _cutscene().is_playing(), 3.0), "scene begins")
	assert_eq(_step(id), 2)
	await _finishes(id)


func test_the_hero_is_far_away_or_high_up(at: Vector3 = use_parameters([Vector3(214, 30, 366), Vector3(133, 14, 256), Vector3(236, 9, 352)])) -> void:
	_arrive(&"kairi")
	_player.global_position = at
	await _finishes(&"kairi")
	await _frames(30)
	assert_lt(_player.global_position.distance_to(_relative(&"kairi").global_position), 3.0, "stands with them")


func test_a_foe_beside_him_cannot_stop_it() -> void:
	var foe := (load("res://characters/enemies/akaname/akaname.tscn") as PackedScene).instantiate() as Node3D
	_game.add_child(foe)
	var home := _friend(&"joen").rescued_spot
	foe.global_position = home.global_position + home.global_basis.z * 5.6 + Vector3.UP * 0.3
	await _frames(20)
	_arrive(&"joen")
	await _finishes(&"joen")
	assert_true(_player.is_alive())


func test_a_slow_child_still_bows_with_the_others() -> void:
	_friend(&"kairi").homecoming_speed = 0.6
	_arrive(&"kairi")
	var scene: Node = _friend(&"kairi").get_node(^"Homecoming")
	assert_true(await _until(func() -> bool: return scene._bows, 8.0))
	assert_true(_friend(&"kairi").horizontal_distance_to(_friend(&"kairi").home_position) < 0.4)
	await _finishes(&"kairi")


func test_skipped_at_any_moment(after: float = use_parameters([0.0, 0.2, 0.5, 2.0, 5.0])) -> void:
	_arrive(&"joen")
	await _until(func() -> bool: return _cutscene().is_playing(), 3.0)
	assert_true(_cutscene()._skip.visible)
	if after > 0.0:
		await get_tree().create_timer(after).timeout
	_cutscene()._skipped = true
	assert_true(await _talk_opens(&"joen", 3.0))
	await _finishes(&"joen")


func test_a_last_blow_as_they_arrive(id: StringName = use_parameters(BOTH)) -> void:
	await _frames(5)
	_arrive(id)
	_player.hurtbox.take_hit(9999.0, _player.global_position)
	assert_true(_player.is_alive(), "nothing hurts him any more")
	await _finishes(id)


func test_the_hero_falls_as_they_arrive(id: StringName = use_parameters(BOTH)) -> void:
	await _frames(5)
	_arrive(id)
	_player.stats.take_damage(9999.0)
	assert_true(await Fixtures.wake_up(get_tree()))
	await _frames(40)
	assert_false(_cutscene().is_playing(), "no scene from far away")
	assert_false(_cutscene().is_waiting())
	assert_false(_player.is_talking)
	assert_true(_friend(id).rescued, "she was home already")
	await _finishes_by_hand(id)


func test_hurt_to_the_end_in_the_same_moment(id: StringName = use_parameters(BOTH)) -> void:
	_arrive(id)
	_friend(id).stats.take_damage(9999.0)
	assert_true(_friend(id).rescued)
	await _finishes(id)


func test_lost_just_before_the_door(id: StringName = use_parameters(BOTH)) -> void:
	var friend := _lead(id)
	friend.place_at(friend.rescued_spot.global_position)
	friend.stats.take_damage(9999.0)
	Missions.escort_arrived(friend.npc_id, StringName(WHO[id]["quest"]))
	assert_false(friend.rescued)
	assert_eq(_step(id), 0)
	await _try_again(id)


func _failed_screen() -> CanvasLayer:
	return Missions._failure


func _try_again(id: StringName) -> void:
	assert_true(await _until(func() -> bool: return _failed_screen() != null and _failed_screen()._waiting, 6.0), "screen shows")
	assert_true(_failed_screen()._what.text.to_lower().contains(String(id)), "names who")
	assert_ne(_failed_screen()._next.text, "")
	assert_true(get_tree().paused)
	_failed_screen()._again.pressed.emit()
	await _frames(5)
	assert_false(get_tree().paused)
	assert_false(_failed_screen().visible)
	assert_false(_player.is_talking)
	var friend := _friend(id)
	assert_lt(friend.global_position.distance_to(friend.lost_position), 0.6)
	assert_true(friend.is_interactable())
	assert_gt(friend.stats.current_health, 0.0)
	assert_eq(_step(id), 0)


func test_failing_twice_and_then_home(id: StringName = use_parameters(BOTH)) -> void:
	var friend := _lead(id)
	for time in 2:
		friend.place_at(Vector3(214, 5.1, 366))
		friend.stats.take_damage(9999.0)
		await _try_again(id)
		_player.global_position = friend.global_position + friend.global_basis.z * 1.5 + Vector3.UP * 0.3
		await _frames(5)
		friend.start_dialogue(_player)
		await _until(func() -> bool: return Dialogue.active and friend.is_talking(), 3.0)
		await _read_on()
		assert_true(friend.is_escorting(), "comes along again")
	_player.global_position = friend.rescued_spot.global_position + friend.rescued_spot.global_basis.z * 5.0 + Vector3.UP * 0.5
	friend.place_at(friend.rescued_spot.global_position)
	await _finishes(id)


func test_both_fall_at_once(id: StringName = use_parameters(BOTH)) -> void:
	var friend := _lead(id)
	friend.place_at(Vector3(214, 5.1, 366))
	_player.global_position = Vector3(214, 5.3, 368)
	await _frames(5)
	friend.stats.take_damage(9999.0)
	_player.stats.take_damage(9999.0)
	assert_eq(Missions._popups.filter(func(popup: Dictionary) -> bool: return popup["speaker"] == "Mission Failed").size(), 1)
	assert_true(await Fixtures.wake_up(get_tree()))
	await _try_again(id)


func test_waits_for_an_open_menu_and_a_talk() -> void:
	var talker: NPC = _game.get_node(^"Map/Village/NPCs/Yohei")
	_player.enter_dialogue()
	_arrive(&"kairi")
	await _frames(60)
	assert_false(_cutscene().is_playing())
	_player.exit_dialogue()
	get_tree().paused = true
	await _frames(60)
	assert_false(_cutscene().is_playing())
	get_tree().paused = false
	assert_not_null(talker)
	await _finishes(&"kairi")


func test_a_full_bag() -> void:
	for i in 200:
		if not Inventory.add(&"iron_sword" if i % 2 == 0 and Items.exists(&"iron_sword") else &"sword", 1):
			break
	_arrive(&"joen")
	var coins := Money.balance
	await _finishes(&"joen")
	assert_eq(Money.balance, coins + 400)


func _reload(missions: Dictionary, id: StringName, saved: Dictionary) -> void:
	missions = JSON.parse_string(JSON.stringify(missions))
	saved = JSON.parse_string(JSON.stringify(saved))
	_close()
	_open()
	Missions.load_state(missions)
	_friend(id).load_state(saved)
	await _frames(10)


func test_saved_and_quit_in_the_scene(id: StringName = use_parameters(BOTH)) -> void:
	_arrive(id)
	var missions := Missions.save_state()
	var saved := _friend(id).save_state()
	await _until(func() -> bool: return _cutscene().is_playing(), 3.0)
	await _frames(40)
	var states := [[missions, saved], [Missions.save_state(), _friend(id).save_state()]]
	_cutscene()._skipped = true
	await _talk_opens(id)
	for state: Array in states:
		await _reload(state[0], id, state[1])
		assert_false(_cutscene().is_playing())
		assert_true(_friend(id).rescued)
		await _finishes_by_hand(id)


func test_an_older_save_at_each_step(id: StringName = use_parameters(BOTH)) -> void:
	var quest := String(WHO[id]["quest"])
	for step in 3:
		await _reload({"active": [quest], "done": BEFORE, "steps": {quest: step}}, id, {})
		if step < 2:
			assert_eq(_step(id), 0)
			assert_true(_friend(id).is_interactable())
			Missions._popups.clear()
			_player.global_position = _friend(id).global_position + _friend(id).global_basis.z * 1.5 + Vector3.UP * 0.3
			await _frames(5)
			_friend(id).start_dialogue(_player)
			await _until(func() -> bool: return Dialogue.active and _friend(id).is_talking(), 3.0)
			await _read_on()
			assert_true(_friend(id).is_escorting())
			_player.global_position = _friend(id).rescued_spot.global_position + _friend(id).rescued_spot.global_basis.z * 4.0 + Vector3.UP * 0.5
			_friend(id).place_at(_friend(id).rescued_spot.global_position)
			await _finishes(id)
		else:
			await _finishes_by_hand(id)


func test_an_unread_failure_is_kept(old: bool = use_parameters([false, true])) -> void:
	_lead(&"kairi").stats.take_damage(9999.0)
	var missions := Missions.save_state()
	if old:
		missions["unread"] = [{"speaker": "Mission Failed", "text": "Kairi got too scared and ran back into the forest. Find her and try again."}]
	await _reload(missions, &"kairi", _friend(&"kairi").save_state())
	assert_true(await _until(func() -> bool: return _failed_screen()._waiting, 6.0))
	assert_eq(_failed_screen()._place.visible, not old)
	_failed_screen()._again.pressed.emit()
	await _frames(3)
	assert_false(get_tree().paused)


func test_tetsu_goes_back_to_work() -> void:
	_arrive(&"joen")
	await _finishes(&"joen")
	Missions._popups.clear()
	var tetsu := _relative(&"joen")
	var work := tetsu.get_node(^"Work")
	_player.global_position += Vector3(4, 0.3, 0)
	assert_true(await _until(func() -> bool:
		Missions._popups.clear()
		return work._job == &"heat" and work.is_working(), 40.0), "job %s, state %s" % [work._job, tetsu.state_machine.current_state.name])
