extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const WORKERS: Array[String] = ["farmer", "tetsu", "hisako", "fisherman"]
const STANDERS: Array[String] = ["kazuo", "yohei", "mitsu", "genzo"]

var _missions: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()


func after_all() -> void:
	Missions.load_state(_missions)


func before_each() -> void:
	_clear_dialogue()
	Missions.load_state({"active": []})
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40, 1, 40)
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child_autofree(floor_body)


func after_each() -> void:
	get_tree().paused = false
	_clear_dialogue()


func _clear_dialogue() -> void:
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	for label in Dialogue.option_box.get_children():
		label.free()


func _villager(id: String, at := Vector3.ZERO) -> NPC:
	var npc: NPC = (load("res://characters/npcs/%s.tscn" % id) as PackedScene).instantiate()
	npc.position = at
	add_child_autofree(npc)
	return npc


func _player(at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = at
	return add_child_autofree(player)


func _clip(npc: NPC) -> StringName:
	return StringName(npc.get_node("Work").animations.current_animation)


func _until(done: Callable, seconds := 3.0) -> bool:
	return await Fixtures.wait_for(get_tree(), done, seconds)


func test_each_villager_works_from_the_start_with_clips_that_loop(id: String = use_parameters(WORKERS + STANDERS)) -> void:
	var npc := _villager(id)
	await wait_process_frames(3)
	var job := npc.get_node("Work")
	assert_true(job.is_working())
	assert_eq(_clip(npc), job.work)
	for clip: StringName in [job.work, job.rest]:
		assert_true(job.animations.has_animation(clip), clip)
		assert_eq(job.animations.get_animation(clip).loop_mode, Animation.LOOP_LINEAR)


func test_talking_stops_the_work_turns_him_and_work_goes_on_after(id: String = use_parameters(WORKERS)) -> void:
	var npc := _villager(id)
	var player := _player(Vector3(0.9, 0.1, -0.9))
	var job := npc.get_node("Work")
	await wait_physics_frames(20)
	assert_eq(_clip(npc), job.work, "works on with the player beside him")
	npc.start_dialogue(player)
	assert_true(await _until(func() -> bool: return Dialogue.active))
	assert_false(get_tree().paused)
	assert_eq(_clip(npc), &"rest")
	assert_true(await _until(func() -> bool: return absf(angle_difference(npc.rotation.y, npc.yaw_to(npc._scene.open_yaw(npc.global_position, player.global_position)))) < 0.05), "turns all the way while the talk holds the game")
	var before: float = job.animations.current_animation_position
	await _until(func() -> bool: return false, 0.2)
	assert_ne(job.animations.current_animation_position, before, "still breathes")
	Dialogue._choose(0)
	assert_false(npc.is_talking())
	assert_false(job.is_working(), "turns back first")
	get_tree().paused = true
	await _until(func() -> bool: return false, 0.2)
	assert_eq(_clip(npc), &"rest", "a popup after the talk leaves the tool down")
	get_tree().paused = false
	assert_true(await _until(func() -> bool: return _clip(npc) == job.work), "back to work")
	assert_almost_eq(angle_difference(npc.rotation.y, npc.home_yaw), 0.0, 0.21)


func test_mission_moments_after_a_talk_let_him_go_back_to_work() -> void:
	Missions.load_state({"active": ["where_am_i"]})
	var npc := _villager("fisherman")
	var player := _player(Vector3(0.9, 0.1, -0.9))
	var job := npc.get_node("Work")
	await wait_physics_frames(20)
	npc.start_dialogue(player)
	assert_true(await _until(func() -> bool: return Dialogue.active))
	Dialogue._choose(0)
	assert_true(Missions.has_popups())
	assert_true(await _until(func() -> bool: return _clip(npc) == job.work), "back to work")
	assert_almost_eq(angle_difference(npc.rotation.y, 0.0), 0.0, 0.21)


func test_a_pause_freezes_the_work_where_it_was() -> void:
	var npc := _villager("tetsu")
	await wait_process_frames(3)
	var job := npc.get_node("Work")
	get_tree().paused = true
	var before: float = job.animations.current_animation_position
	await _until(func() -> bool: return false, 0.2)
	assert_eq(job.animations.current_animation_position, before)
	assert_eq(_clip(npc), job.work)


func test_the_ending_stands_him_still_while_it_holds_the_game() -> void:
	var npc := _villager("kazuo")
	await wait_process_frames(3)
	var job := npc.get_node("Work")
	get_tree().paused = true
	job.animations.process_mode = Node.PROCESS_MODE_ALWAYS
	await _until(func() -> bool: return false, 0.2)
	assert_eq(_clip(npc), job.rest)
	var before: float = job.animations.current_animation_position
	await _until(func() -> bool: return false, 0.2)
	assert_ne(job.animations.current_animation_position, before)


func test_the_fisherman_puts_his_rod_up_away_from_his_spot() -> void:
	var npc := _villager("fisherman")
	await wait_process_frames(3)
	npc.global_position = Vector3(8, 0.1, 0)
	npc.home_position = npc.global_position
	assert_true(await _until(func() -> bool: return _clip(npc) == &"rest"))
	npc.global_position = Vector3.ZERO
	npc.home_position = Vector3.ZERO
	assert_true(await _until(func() -> bool: return _clip(npc) == &"work"))


func test_two_of_a_kind_do_not_move_in_step() -> void:
	seed(7)
	var first := _villager("farmer")
	var second := _villager("farmer", Vector3(3, 0, 0))
	await wait_process_frames(2)
	var apart: float = absf(first.get_node("Work").animations.current_animation_position - second.get_node("Work").animations.current_animation_position)
	assert_gt(apart, 0.05)


func test_a_player_close_by_still_turns_the_ones_who_only_stand(id: String = use_parameters(STANDERS)) -> void:
	var npc := _villager(id)
	_player(Vector3(1.6, 0.1, 0.0))
	assert_true(await _until(func() -> bool: return npc.rotation.y > 1.2))
	assert_eq(_clip(npc), npc.get_node("Work").rest)


func test_a_merchant_opens_the_shop_and_goes_on_after_it() -> void:
	var shop: Node = add_child_autofree(preload("res://shop/shop.tscn").instantiate())
	var npc := _villager("genzo")
	var player := _player(Vector3(0.0, 0.1, 1.2))
	await wait_physics_frames(5)
	npc.start_dialogue(player)
	assert_true(await _until(func() -> bool: return Dialogue.active))
	Dialogue._choose(npc.options.find("Shop"))
	assert_true(shop.visible)
	assert_true(npc.dialogue_camera.current)
	await _until(func() -> bool: return false, 0.2)
	assert_ne(_clip(npc), npc.get_node("Work").work)
	shop.close()
	assert_true(await _until(func() -> bool: return _clip(npc) == npc.get_node("Work").work))


func test_they_turn_with_steps_and_the_talk_starts_at_once(id: String = use_parameters(WORKERS + STANDERS)) -> void:
	var npc := _villager(id)
	var player := _player(Vector3(0.05, 0.05, -1.3))
	await wait_physics_frames(20)
	var from := npc.rotation.y
	npc.start_dialogue(player)
	assert_true(await _until(func() -> bool: return Dialogue.active, 0.6), "talks at once")
	assert_lt(absf(angle_difference(from, npc.rotation.y)), deg_to_rad(60.0), "the words come before the turn is done")
	var fastest := 0.0
	var last := npc.rotation.y
	var toward := npc.yaw_to(npc._scene.open_yaw(npc.global_position, player.global_position))
	var eye := npc.dialogue_camera.global_transform
	for i in 180:
		await get_tree().physics_frame
		fastest = maxf(fastest, absf(angle_difference(last, npc.rotation.y)))
		last = npc.rotation.y
	assert_almost_eq(angle_difference(npc.rotation.y, toward), 0.0, 0.05)
	assert_lt(fastest, NPC.TURN_FASTEST / Engine.physics_ticks_per_second * 1.1)
	assert_between(npc.gestures._steps.steps, 3, 14)
	assert_false(npc.gestures._steps.is_stepping(), "both feet at rest")
	assert_true(npc.dialogue_camera.global_transform.is_equal_approx(eye), "the view stays")


func test_a_merchant_follows_with_his_head_first() -> void:
	var npc := _villager("yohei")
	var player := _player(Vector3(1.0, 0.05, 1.7))
	await wait_physics_frames(40)
	assert_true(npc.is_watching())
	assert_almost_eq(npc.rotation.y, 0.0, 0.01, "only his head")
	assert_gt(npc.gestures._look.y, 0.3)
	player.position = Vector3(1.7, 0.05, -0.8)
	assert_true(await _until(func() -> bool: return npc.rotation.y > 1.6, 3.0), "then his body")


func test_the_hoe_leaves_a_mark_with_each_blow() -> void:
	var npc := _villager("farmer")
	_player(Vector3(0, 0.05, 6))
	var marks := npc.get_node("HoeMarks")
	var blows := [0]
	npc.get_node("Work").struck.connect(func() -> void: blows[0] += 1)
	assert_true(await _until(func() -> bool: return blows[0] > 0, 8.0))
	assert_true(marks._clods.emitting and marks._dust.emitting)
	assert_true(marks._earth.is_open_at(marks._clods.global_position), "the ground is open there")
	assert_almost_eq(marks._clods.global_position.y, 0.0, 0.05, "on the ground")


func test_the_forge_crackles_with_its_sparks() -> void:
	var forge := (load("res://assets/village/forge.tscn") as PackedScene).instantiate()
	add_child_autofree(forge)
	var burn := (forge.get_node(^"AnimationPlayer") as AnimationPlayer).get_animation(&"burn")
	var times := {}
	for path: NodePath in [^"Sparks:emitting", ^"Crackle:playing"]:
		var track := burn.find_track(path, Animation.TYPE_VALUE)
		times[path] = range(burn.track_get_key_count(track)).map(func(i: int) -> float: return burn.track_get_key_time(track, i))
	assert_eq(times[^"Crackle:playing"], times[^"Sparks:emitting"])
	assert_not_null((forge.get_node(^"Crackle") as AudioStreamPlayer3D).stream)
