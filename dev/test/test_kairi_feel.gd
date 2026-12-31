extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const WAIT := 8.0

var _her: EscortNPC


func before_each() -> void:
	Missions.load_state({"active": ["lost_kairi"]})
	Inventory.load_state({})


func after_each() -> void:
	if Dialogue.active:
		Dialogue._choose(0)
	get_tree().paused = false
	Missions.load_state({})
	Inventory.load_state({})


func _meet(with_doll: bool) -> void:
	var floor_body := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(20.0, 1.0, 20.0)
	box.position.y = -0.5
	floor_body.add_child(box)
	add_child_autofree(floor_body)
	_her = (load("res://characters/npcs/kairi.tscn") as PackedScene).instantiate()
	add_child_autofree(_her)
	var player := PLAYER.instantiate() as Player
	player.position = Vector3(0.0, 0.0, 1.5)
	add_child_autofree(player)
	if with_doll:
		Inventory.add(&"baby_doll", 1)
	await wait_physics_frames(10)
	if with_doll:
		player.offer(&"baby_doll")


func _until(check: Callable, seconds := WAIT) -> bool:
	return await Fixtures.wait_for(get_tree(), check, seconds)


func _act() -> StringName:
	return _her.gestures.feel._act


func test_she_cries_with_wet_cheeks_and_shut_eyes() -> void:
	await _meet(false)
	await wait_seconds(1.0)
	var feel := _her.gestures.feel
	assert_true(_her.is_crying())
	assert_true(_her.anim_player.is_playing())
	assert_gt(feel._now[&"squeeze"], 0.9)
	assert_true(feel._tears.visible)
	assert_true(_her.gestures._hands.is_closed("l"))
	assert_true(await _until(func() -> bool: return feel._drops.any(func(drop: KairiFeel.Drop) -> bool: return drop.node.visible)))


func test_she_takes_her_doll_and_keeps_it_on_the_way() -> void:
	await _meet(true)
	_her.start_dialogue(_her.get_player())
	var feel := _her.gestures.feel
	assert_true(await _until(func() -> bool: return _act() == &"take"))
	assert_not_null(feel._offer(), "the hero still holds it out")
	assert_true(await _until(feel.has_doll))
	assert_true(await _until(func() -> bool: return _act() == &"hug"))
	assert_null(feel._offer())
	assert_null(feel._hero_arms)
	Dialogue._choose(0)
	assert_true(_her.is_escorting())
	assert_true(await _until(func() -> bool: return feel._doll_place == &"carry" and feel._doll_moved >= 1.0))
	assert_true(feel.has_doll())
	assert_true(feel.holds_left())
	assert_false("l" in _her.gestures._open_hands())
	assert_true("r" in _her.gestures._open_hands())


func test_a_talk_cut_short_still_gives_her_the_doll() -> void:
	await _meet(true)
	_her.start_dialogue(_her.get_player())
	assert_true(await _until(func() -> bool: return Dialogue.active and _act() == &"scared"))
	Dialogue._choose(0)
	var feel := _her.gestures.feel
	assert_true(await _until(func() -> bool: return _act() == &"" and feel._doll_place == &"carry"))
	assert_true(await _until(func() -> bool: return feel._offer() == null and feel._hero_arms == null))


func test_found_again_she_has_it_in_her_sash() -> void:
	await _meet(false)
	var feel := _her.gestures.feel
	assert_true(await _until(func() -> bool: return feel._doll_place == &"sash"))
	_her.start_dialogue(_her.get_player())
	assert_true(await _until(func() -> bool: return _act() == &"calm"))
	assert_true(await _until(func() -> bool: return _act() == &"" and feel._doll_place == &"carry"))
	assert_false(_her.is_crying())
	assert_true(await _until(func() -> bool: return not feel._tears.visible))


func test_before_her_quest_she_has_no_doll() -> void:
	Missions.load_state({})
	await _meet(false)
	await wait_seconds(0.5)
	assert_false(_her.gestures.feel.has_doll())


func test_home_again_it_waits_in_her_sash_while_both_hands_are_busy() -> void:
	Missions.load_state({"active": [], "done": ["lost_kairi"]})
	await _meet(false)
	var feel := _her.gestures.feel
	assert_true(await _until(func() -> bool: return _her.rescued and feel._doll_place == &"carry"))
	_her.gestures.hands_full = true
	assert_true(await _until(func() -> bool: return feel._doll_place == &"sash" and not feel.holds_left()))
	_her.gestures.hands_full = false
	assert_true(await _until(func() -> bool: return feel._doll_place == &"carry"))
	_her.take_item(&"cliff_flower")
	assert_eq(_her.gestures._held_side, "r")


func test_a_stranger_scares_her_and_she_cries_on() -> void:
	Missions.load_state({})
	await _meet(false)
	_her.start_dialogue(_her.get_player())
	assert_true(await _until(func() -> bool: return _act() == &"scared"))
	assert_true(_her.is_crying())
	assert_false(await _until(func() -> bool: return _act() != &"scared", 1.0))
	assert_true(await _until(func() -> bool: return Dialogue.active))
	Dialogue._choose(0)
	assert_true(await _until(func() -> bool: return _act() == &""))
	assert_true(_her.is_crying())


func test_lost_again_she_cries_with_the_doll_in_her_sash() -> void:
	await _meet(true)
	_her.start_dialogue(_her.get_player())
	assert_true(await _until(_her.gestures.feel.has_doll))
	Dialogue._choose(0)
	_her.fail_escort("")
	_her._send_back()
	assert_true(await _until(func() -> bool: return _her.is_crying() and _act() == &""))
	assert_true(await _until(func() -> bool: return _her.gestures.feel._doll_place == &"sash"))


func test_her_close_picture_waits_for_the_glide() -> void:
	await _meet(false)
	var player := _her.get_player() as Player
	_her.start_dialogue(player)
	assert_true(await _until(func() -> bool: return is_instance_valid(_her._scene)))
	var scene: Node = _her._scene
	scene._part = 0
	scene._time = 0.0
	assert_true(scene.is_gliding())
	var feel: Node = _her.gestures.feel
	var early := false
	var end := Time.get_ticks_msec() + 4000
	while feel._shot_time < 0.0 and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		early = early or (feel._shot_time >= 0.0 and scene.is_gliding())
	assert_gt(feel._shot_time, -1.0, "it came")
	assert_false(early)
