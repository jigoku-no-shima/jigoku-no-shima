extends "res://dev/test/ending_yard.gd"


func test_a_full_bag_loses_nothing() -> void:
	for i in Inventory.capacity():
		Inventory.add([&"sword", &"axe", &"katana", &"tanto", &"naginata", &"oni_club", &"destiny_sword", &"wooden_mallet", &"twin_sickles", &"shield", &"iron_shield", &"hat", &"halo", &"monk_hood", &"fishing_hat", &"rice_hat", &"oni_mask", &"samurai_armor", &"samurai_helmet", &"shin_guards"][i], 1)
	var world: Node = load("res://systems/world_state/world_state.gd").new()
	_root.add_child(world)
	await _start(MEZU)
	assert_false(Inventory.can_add(&"mezu_shackle", 1), "full")
	_beat()
	assert_eq(world.save_state()["owed"], ["mezu_shackle"])
	await _play_through()
	assert_eq(Inventory.count(&"mezu_shackle"), 0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.save_state()))
	world._owed.clear()
	world.load_state(saved)
	await wait_physics_frames(3)
	Inventory.remove(&"hat", 1)
	assert_eq(Inventory.count(&"mezu_shackle"), 1, "as soon as there is room")
	Inventory.remove(&"axe", 1)
	assert_eq(Inventory.count(&"mezu_shackle"), 1, "once")
	assert_eq(world.save_state()["owed"], [])


func test_mission_complete_waits_for_the_end() -> void:
	await _start(GOZU)
	Missions.load_state({"active": ["warden"], "steps": {"warden": 0}})
	_beat()
	assert_true(Missions.is_done(&"warden"), "a save keeps it at once")
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	while _scene.is_playing():
		assert_false(Fixtures.popup_shown(), "not over the scene")
		await get_tree().process_frame
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 3.0), "then it shows")
	assert_eq(Fixtures.popup_kind(), "Mission Complete")
	Missions._popups.clear()
	Fixtures.close_popup()
	get_tree().paused = false


func test_the_pause_menu_stays_shut_in_it() -> void:
	await _start(GOZU)
	var menu: CanvasLayer = load("res://menu/pause_menu.tscn").instantiate()
	_root.add_child(menu)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var press := InputEventAction.new()
	press.action = &"pause"
	press.pressed = true
	get_viewport().push_input(press)
	await get_tree().process_frame
	assert_false(menu.visible)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_fire_left_on_the_ground_never_hurts() -> void:
	await _start(GOZU)
	var gozu := _boss as GozuBoss
	gozu._burns.append(gozu.Burn.spawn(gozu, Vector3(-4, 0, 3), Vector3(4, 0, 3)))
	_player.stats.set_current(1.0, 100.0)
	_beat()
	await _play_through()
	await wait_seconds(1.0)
	assert_eq(_player.stats.current_health, 1.0)


func test_a_beaten_boss_that_loads_has_no_scene() -> void:
	await _start(GOZU)
	(_boss as ArenaBoss).remove_beaten()
	await wait_physics_frames(5)
	assert_false(_scene.is_playing())
	assert_true(Missions.is_processing())


func test_a_save_in_the_scene_keeps_everything() -> void:
	await _start(GOZU, Vector3(0, 4, 5))
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	for i in 10:
		await get_tree().process_frame
	var spot: Array = _player.save_state()["position"]
	assert_almost_eq(float(spot[1]), 0.0, 0.1)
	assert_eq(Inventory.save_state()["mission"].get("gate_seal", Inventory.save_state()["mission"].get(&"gate_seal")), 1)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))


func _add_bars() -> Node:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = 20.0
	round_shape.height = 20.0
	shape.shape = round_shape
	arena.add_child(shape)
	_root.add_child(arena)
	_boss.arena = arena
	if _boss is CedarBoss:
		Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": _cedar_step()}})
	var bars: Node = BARS.instantiate()
	_root.add_child(bars)
	return bars


func _cedar_step() -> int:
	var steps: Array = load("res://systems/missions/sticky_situation.tres").steps
	return steps.find_custom(func(step: MissionStep) -> bool: return step.kind == MissionStep.Kind.DEFEAT and step.target == &"cedar")


func _bars_in(bars: Node) -> int:
	return bars.get_children().filter(func(child: Node) -> bool: return child is BossBar and not child.is_queued_for_deletion()).size()


func test_the_health_bar_goes_at_once_and_never_comes_back(kind: PackedScene = use_parameters(ALL)) -> void:
	await _start(kind)
	var bars := _add_bars()
	assert_true(await Fixtures.wait_for(get_tree(), bars.shows_boss_bar, 5.0), "shows in the fight")
	assert_eq(_bars_in(bars), 1)
	_beat()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_bars_in(bars), 0, "gone at once")
	var seen := 0
	var played := false
	var end := Time.get_ticks_msec() + 17000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		seen += _bars_in(bars)
		played = played or _scene.is_playing()
	assert_true(played)
	assert_false(_scene.is_playing())
	assert_eq(seen, 0, "frames with a bar")


func test_the_health_bar_comes_back_after_a_reset_and_a_death() -> void:
	await _start(GOZU)
	var bars := _add_bars()
	assert_true(await Fixtures.wait_for(get_tree(), bars.shows_boss_bar, 5.0))
	_boss.stats.take_damage(50.0)
	_player.global_position = Vector3(50, 0.05, 0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _bars_in(bars) == 0, 8.0), "left the arena")
	_player.global_position = Vector3(0, 0.05, 6)
	assert_true(await Fixtures.wait_for(get_tree(), bars.shows_boss_bar, 5.0))
	await wait_process_frames(2)
	assert_eq(bars._boss_bar._health.r, 1.0, "full again")
	_boss.stats.take_damage(50.0)
	_player.stats.take_damage(99999.0)
	await wait_physics_frames(5)
	assert_true(_boss.is_alive())
	_boss.reset_fight()
	await wait_process_frames(3)
	assert_eq(_bars_in(bars), 1, "one bar")
	assert_eq(bars._boss_bar._health.r, 1.0)


func test_the_seal_on_his_belt_is_the_one_that_flies() -> void:
	await _start(GOZU)
	var belt := _boss.get_node(^"Model").find_child("GateSeal", true, false) as Node3D
	assert_true(belt.is_visible_in_tree())
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var ending := _root.get_node(^"BossEnding") as BossEnding
	assert_eq(ending.item.get_child(0).scene_file_path, belt.scene_file_path)
	var both := 0
	var last := belt.global_position
	while _scene.is_playing() and ending.time < ending.rip_at + 0.3:
		await get_tree().process_frame
		both += 1 if belt.is_visible_in_tree() == ending.item.is_visible_in_tree() else 0
		if belt.is_visible_in_tree():
			last = belt.global_position
	assert_eq(both, 0, "always exactly one")
	assert_lt(ending.item_place(ending.rip_at).distance_to(last), 0.05)


func test_the_tongue_never_jumps() -> void:
	await _start(GIANT)
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var ending: Variant = _root.get_node(^"BossEnding")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending.time >= ending.rip_at, 4.0))
	ending.set_process(false)
	var before: Array[Quaternion] = []
	var worst_step := 0.0
	var worst_bend := 0.0
	var moment: float = ending.rip_at
	while moment < ending.length:
		ending.time = moment
		ending._move_item()
		var now: Array[Quaternion] = []
		for i in ending.BONES:
			now.append((ending._bones.get_bone_pose(i) as Transform3D).basis.get_rotation_quaternion())
			if i > 0:
				worst_bend = maxf(worst_bend, now[i].angle_to(now[i - 1]))
			if not before.is_empty():
				worst_step = maxf(worst_step, now[i].angle_to(before[i]))
		before = now
		moment += 1.0 / 60.0
	ending.set_process(true)
	assert_lt(rad_to_deg(worst_step), 20.0, "turn in one frame")
	assert_lt(rad_to_deg(worst_bend), 45.0, "bend between two pieces")
	gut.p("tongue: %.1f degrees a frame, %.1f degrees a piece" % [rad_to_deg(worst_step), rad_to_deg(worst_bend)])


func test_enmas_own_bar_still_burns_away_with_its_sound() -> void:
	await _start(ENMA)
	Missions.load_state({"active": ["jigoku_no_shima"]})
	var bars := _add_bars()
	assert_true(await Fixtures.wait_for(get_tree(), bars.shows_boss_bar, 5.0))
	var bar: BossBar = bars._boss_bar
	assert_not_null(_boss.bar, "brings his own")
	_beat()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(bars._fallen_bar, bar, "plays its fall")
	assert_true(bar.visible)
	assert_not_null(bar.fall_sound)
	assert_eq(bar._voice.stream, bar.fall_sound)
	assert_true(bar._voice.playing)
	var left: WeakRef = weakref(bar)
	var since := Time.get_ticks_msec()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return left.get_ref() == null, 12.0), "then it goes")
	gut.p("enma bar: gone after %d ms" % (Time.get_ticks_msec() - since))
	assert_eq(_bars_in(bars), 0)
	await wait_seconds(1.0)
	assert_eq(_bars_in(bars), 0, "never back")


func _add_torches() -> Node3D:
	var torches: Node3D = (load("res://levels/map/late_torches.gd") as GDScript).new()
	torches.boss = _boss
	for spot: Vector3 in [Vector3(-9, 2.3, -6), Vector3(9, 2.3, -6)]:
		var torch: Node3D = (load("res://assets/cave/torch_wall.tscn") as PackedScene).instantiate()
		torch.position = spot
		torches.add_child(torch)
	_root.add_child(torches)
	return torches


func _burning(torches: Node3D) -> int:
	return torches.get_children().filter(func(torch: Node) -> bool: return torch.get_node(^"Light").visible and torch.get_node(^"Fire").visible).size()


func test_his_fire_lights_the_torches_as_it_arrives() -> void:
	await _start(GOZU)
	var torches := _add_torches()
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var ending: BossEnding = _root.get_node(^"BossEnding")
	assert_eq(ending._flames.size(), 2)
	var early := 0
	while ending.time < ending.rip_at:
		for flame: Node3D in ending._flames:
			var near: bool = flame.place((ending.time - ending.LIFT_AT) / flame._seconds).distance_to(flame.torch.global_position) < 1.0
			early += 1 if flame.torch.get_node(^"Light").visible and not near else 0
		await get_tree().process_frame
	assert_eq(early, 0, "no torch burns before its flame is there")
	assert_eq(_burning(torches), 2, "both before the seal tears off")
	assert_false(_boss.look.burning, "nothing left on his horns")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0))
	assert_false(is_instance_valid(_boss) and _boss.visible, "faded in the scene")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 6.0))
	assert_eq(_burning(torches), 2)


func test_the_torches_burn_however_early_the_scene_stops() -> void:
	await _start(GOZU)
	var torches := _add_torches()
	_beat()
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0))
	await get_tree().process_frame
	var ending: BossEnding = _root.get_node(^"BossEnding")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return ending.time > 0.2, 3.0))
	assert_eq(_burning(torches), 0)
	ending._skip()
	assert_eq(_burning(torches), 2)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 22.0))
	assert_eq(_burning(torches), 2)


func test_dying_on_the_same_blow_still_lights_the_torches() -> void:
	await _start(GOZU)
	var torches := _add_torches()
	_beat()
	_player.stats.take_damage(99999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_boss), 12.0))
	assert_false(_scene.is_playing())
	assert_eq(_burning(torches), 2)
