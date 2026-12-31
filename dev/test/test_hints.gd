extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const HINTS := preload("res://ui/hints/hints.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const SHRINE := preload("res://levels/map/shrine_checkpoint.gd")
const ALL: Array[StringName] = [&"move", &"attack", &"lock_on", &"hotbar", &"food", &"shrine", &"menus", &"boss_lock_on"]

var _root: Node3D
var _player: Player
var _hints: CanvasLayer
var _missions: Dictionary
var _bag: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real settings"
	return false


func before_all() -> void:
	Fixtures.register_items()
	_missions = Missions.save_state()
	_bag = Inventory.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_bag)
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_body)
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)


func after_each() -> void:
	Input.action_release(&"run")
	Dialogue.active = false
	Settings.set_hints(true)
	Inventory.load_state({})


func _add_hints(fresh: Array[StringName]) -> void:
	_hints = HINTS.instantiate()
	_root.add_child(_hints)
	var shown := []
	for id in ALL:
		if id not in fresh:
			shown.append(String(id))
	_hints.load_state({"shown": shown})


func _shows(id: StringName, seconds := 3.0) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._current == id and _hints._panel.modulate.a > 0.0, seconds)


func _finish() -> void:
	_hints._left = 0.0
	await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._current == &"" and _hints._panel.modulate.a == 0.0, 2.0)


func _assert_quiet() -> void:
	await wait_process_frames(5)
	assert_eq(_hints._current, &"", "nothing shows")
	assert_eq(_hints._queue, [] as Array[StringName], "nothing waits")


func _spawn_gaki(at: Vector3) -> Enemy:
	var enemy: Enemy = GAKI.instantiate()
	enemy.position = at
	_root.add_child(enemy)
	return enemy


func _noticed(enemy: Enemy) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return enemy.state_machine.current_state != null and enemy.state_machine.current_state.name in [&"Alert", &"Chase", &"Attack"], 3.0)


func _press(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_process_frames(1)


func _keys(actions: Array[StringName]) -> String:
	var text := ""
	for action in actions:
		text += ControlsMenu.key_name(action)
	return text


func test_move_hint_shows_at_start_with_keys_and_ends_on_run() -> void:
	_add_hints(ALL)
	assert_true(await _shows(&"move"), "move shows first")
	assert_eq(_hints._text.text, "%s to move, %s to run" % [_keys([&"forward", &"left", &"back", &"right"]), ControlsMenu.key_name(&"run")])
	var run := InputEventAction.new()
	run.action = &"run"
	run.pressed = true
	await _press(run)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._current == &"", 1.0), "running ends it early")
	assert_has(_hints.save_state()["shown"], "move")


func test_hint_leaves_after_its_hold() -> void:
	_add_hints([&"move"])
	assert_true(await _shows(&"move"))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._current == &"", _hints.HOLD + 1.0), "gone after hold")


func test_enemy_already_there_shows_attack_then_lock_on() -> void:
	var gaki := _spawn_gaki(Vector3(0, 0, -4))
	_add_hints([&"attack", &"lock_on"])
	assert_true(await _noticed(gaki))
	assert_true(await _shows(&"attack"), "attack first")
	assert_string_contains(_hints._text.text, ControlsMenu.key_name(&"block"))
	assert_true(&"lock_on" in _hints._queue, "lock on waits its turn")
	await _finish()
	assert_true(await _shows(&"lock_on"), "then lock on")
	assert_eq(_hints._text.text, "%s to lock on to an enemy" % ControlsMenu.key_name(&"lock_on"))


func _spawn_boss(introduced: bool) -> Boss:
	var boss: Boss = MEZU.instantiate()
	boss.position = Vector3(0, 0, -8)
	boss.barrier = autofree(ArenaBarrier.new())
	boss.barrier._intro_playing = not introduced
	_root.add_child(boss)
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(3)
	boss._target = _player
	return boss


func _chase(boss: Boss) -> void:
	boss.state_machine.change_state(&"Idle")
	boss.state_machine.change_state(&"Chase")


func test_the_first_boss_shows_lock_on_after_its_entrance_and_only_once() -> void:
	_add_hints([&"lock_on", &"boss_lock_on"])
	var boss := await _spawn_boss(false)
	_chase(boss)
	await _assert_quiet()
	boss.barrier._intro_playing = false
	boss.global_position.z = -20.0
	await _assert_quiet()
	boss.global_position.z = -8.0
	assert_true(await _shows(&"boss_lock_on"))
	assert_eq(_hints._text.text, "Middle mouse button: lock on")
	Settings.set_binding(&"lock_on", false, _key_event(KEY_G))
	assert_eq(_hints._text.text, "G: lock on")
	_hints._using_pad = true
	Settings.reset_bindings()
	assert_eq(_hints._text.text, "RB: lock on")
	await _finish()
	_chase(boss)
	await _assert_quiet()
	var data: Dictionary = JSON.parse_string(JSON.stringify(_hints.save_state()))
	_hints.free()
	_hints = HINTS.instantiate()
	_root.add_child(_hints)
	_hints.load_state(data)
	_chase(boss)
	await _assert_quiet()


func _key_event(physical: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = physical
	return key


func test_enemy_spawned_later_shows_attack_once() -> void:
	_add_hints([&"attack", &"lock_on"])
	await wait_process_frames(2)
	assert_eq(_hints._current, &"", "quiet before any enemy")
	var first := _spawn_gaki(Vector3(0, 0, -4))
	assert_true(await _noticed(first))
	assert_true(await _shows(&"attack"))
	await _finish()
	assert_true(await _shows(&"lock_on"))
	await _finish()
	var second := _spawn_gaki(Vector3(0, 0, 4))
	assert_true(await _noticed(second), "second enemy noticed too")
	await _assert_quiet()


func test_holding_a_weapon_shows_attack_once() -> void:
	_add_hints([&"attack"])
	Fixtures.equip(_player, &"sword")
	assert_true(await _shows(&"attack"))
	await _finish()
	_player.unequip_item(&"sword")
	Fixtures.equip(_player, &"sword")
	assert_true(_player.is_armed(), "equipped again")
	await _assert_quiet()


func test_equippable_item_in_bag_shows_hotbar_once() -> void:
	_add_hints([&"hotbar"])
	Inventory.add(Fixtures.FISH, 1)
	await _assert_quiet()
	Inventory.add(&"torch", 1)
	assert_true(await _shows(&"hotbar"))
	assert_eq(_hints._text.text, "%s to %s to hold an item from the hotbar" % [ControlsMenu.key_name(&"hotbar_1"), ControlsMenu.key_name(&"hotbar_5")])
	await _finish()
	Inventory.add(&"sword", 1)
	await _assert_quiet()


func test_food_in_bag_shows_food_once() -> void:
	_add_hints([&"food"])
	Inventory.add(&"stew", 1)
	assert_true(await _shows(&"food"))
	assert_string_contains(_hints._text.text, ControlsMenu.key_name(&"attack"))
	await _finish()
	Inventory.add(&"sushi", 1)
	await _assert_quiet()


func _add_shrine(at: Vector3) -> StaticBody3D:
	var shrine := StaticBody3D.new()
	shrine.set_script(SHRINE)
	shrine.collision_layer = 8
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shrine.add_child(shape)
	shrine.position = at
	_root.add_child(shrine)
	return shrine


func test_near_shrine_shows_shrine_once() -> void:
	_add_hints([&"shrine"])
	_add_shrine(Vector3(0, 0.5, -1))
	assert_true(await _shows(&"shrine"))
	await _finish()
	var second := _add_shrine(Vector3(1, 0.5, 0))
	await wait_physics_frames(3)
	assert_true((_player.get_node(^"InteractionArea") as Area3D).overlaps_body(second), "second shrine is near")
	await _assert_quiet()


func test_tracked_mission_shows_menus_once() -> void:
	_add_hints([&"menus"])
	await _assert_quiet()
	Missions.load_state({"active": ["where_am_i"]})
	assert_true(await _shows(&"menus"))
	assert_eq(_hints._text.text, "%s:\u00a0inventory  %s:\u00a0map  %s:\u00a0missions" % [ControlsMenu.key_name(&"inventory"), ControlsMenu.key_name(&"island_map"), ControlsMenu.key_name(&"missions")])
	await _finish()
	Missions.load_state({"active": ["where_am_i", "seek_the_elder"]})
	Missions.track(&"seek_the_elder")
	assert_eq(Missions.tracked(), &"seek_the_elder", "another mission tracked")
	Inventory.add(Fixtures.FISH, 1)
	await _assert_quiet()


func test_a_halo_hit_says_to_take_it_off_but_not_every_swing() -> void:
	_add_hints([])
	var gaki := _spawn_gaki(Vector3(0, 0, -4))
	Fixtures.equip(_player, &"halo")
	await _assert_quiet()
	_player.hitbox.activate()
	_player.hitbox.strike(gaki.hurtbox)
	assert_true(await _shows(&"halo"))
	assert_eq(_hints._text.text, "Take off the Halo to fight")
	_player.hitbox.activate()
	_player.hitbox.strike(gaki.hurtbox)
	await _finish()
	_player.hitbox.activate()
	_player.hitbox.strike(gaki.hurtbox)
	await _assert_quiet()
	_hints._halo_wait = 0.0
	_player.hitbox.activate()
	_player.hitbox.strike(gaki.hurtbox)
	assert_true(await _shows(&"halo"), "again much later")
	_player.unequip_item(&"halo")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._current == &"", 0.5), "gone once it is off")
	await _finish()
	Fixtures.equip(_player, &"halo")
	_player.hitbox.activate()
	_player.hitbox.strike(gaki.hurtbox)
	assert_true(await _shows(&"halo"), "and back when worn again")


func test_the_first_grab_says_how_to_break_it_at_once() -> void:
	_add_hints([&"attack"])
	var enemy := _spawn_gaki(Vector3(0, 0, -1.2))
	assert_true(await _shows(&"attack"))
	enemy.state_machine.change_state(&"Feed")
	assert_true(await _shows(&"grabbed", 0.8), "it cuts in before the bite")
	assert_string_contains(_hints._text.text, _hints._move_name())
	await _finish()
	enemy.state_machine.change_state(&"Chase")
	enemy.state_machine.change_state(&"Feed")
	assert_false(await _shows(&"grabbed", 0.8), "only once")


func test_item_obtained_shows_menus() -> void:
	_add_hints([&"menus"])
	await _assert_quiet()
	Inventory.add(Fixtures.FISH, 1)
	assert_true(await _shows(&"menus"))


func test_shown_hints_persist_through_save() -> void:
	_add_hints([&"move"])
	assert_true(await _shows(&"move"))
	await _finish()
	var data: Dictionary = _hints.save_state()
	assert_eq(data["shown"].size(), ALL.size(), "every id kept")
	_hints.free()
	_hints = HINTS.instantiate()
	_root.add_child(_hints)
	_hints.load_state(JSON.parse_string(JSON.stringify(data)))
	await _assert_quiet()
	_hints.show_hint(&"move")
	await _assert_quiet()


func test_old_save_skips_what_its_progress_proves() -> void:
	_hints = HINTS.instantiate()
	_root.add_child(_hints)
	Missions.load_state({"active": [], "done": ["where_am_i", "lost_kairi"]})
	_hints.load_state({})
	Missions.load_state({"active": []})
	for id in [&"move", &"attack", &"hotbar"]:
		assert_true(id in _hints._shown, "%s skipped" % id)
	for id in [&"lock_on", &"food", &"shrine", &"menus"]:
		assert_false(id in _hints._shown, "%s still to show" % id)
	Missions.load_state({"active": [], "done": ["where_am_i"]})
	_hints.load_state({})
	Missions.load_state({"active": []})
	assert_eq(_hints._shown, [&"move"] as Array[StringName], "only the first mission's basics")
	Missions.load_state({"active": [], "done": ["where_am_i", "lost_kairi"]})
	_hints.load_state({"shown": []})
	Missions.load_state({"active": []})
	assert_eq(_hints._shown, [] as Array[StringName], "a save with hint data keeps it")


func test_new_save_without_progress_shows_move() -> void:
	_hints = HINTS.instantiate()
	_root.add_child(_hints)
	_hints.load_state({})
	assert_true(await _shows(&"move"))


func test_toggle_off_and_talking_hide_the_hint() -> void:
	_add_hints([&"move"])
	assert_true(await _shows(&"move"))
	Settings.set_hints(false)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._panel.modulate.a == 0.0, 1.0), "toggle off hides")
	var left: float = _hints._left
	await wait_seconds(0.3)
	assert_eq(_hints._left, left, "hold waits while hidden")
	Settings.set_hints(true)
	assert_true(await _shows(&"move"), "back on shows it again")
	Dialogue.active = true
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _hints._panel.modulate.a == 0.0, 1.0), "talking hides")


func test_pad_input_switches_to_pad_names() -> void:
	_add_hints([&"move"])
	assert_true(await _shows(&"move"))
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_DPAD_DOWN
	button.pressed = true
	await _press(button)
	button.pressed = false
	await _press(button)
	assert_eq(_hints._text.text, "%s to move, %s to run" % [ControlsMenu.pad_name(&"forward"), ControlsMenu.pad_name(&"run")])
	assert_ne(ControlsMenu.pad_name(&"run"), ControlsMenu.key_name(&"run"), "names differ, so the switch shows")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F9
	key.pressed = true
	await _press(key)
	key.pressed = false
	await _press(key)
	assert_string_contains(_hints._text.text, ControlsMenu.key_name(&"run"), "keys again after a key")


func test_the_strip_fits_its_words() -> void:
	_add_hints([&"menus"])
	_hints._current = &"menus"
	_hints._refresh()
	await get_tree().process_frame
	var short: Rect2 = _hints._panel.get_rect()
	_hints._current = &"shrine"
	_hints._refresh()
	await get_tree().process_frame
	var long: Rect2 = _hints._panel.get_rect()
	assert_lte(short.size.x, long.size.x)
	assert_lt(short.size.y, long.size.y, "long words wrap")
	assert_lt(long.end.x, 432.0, "clear of the hotbar")
	assert_almost_eq(short.end.y, long.end.y, 1.0)


func test_no_hint_touches_the_longest_health_bar() -> void:
	var fresh: Array[StringName] = [&"menus"]
	_add_hints(fresh)
	var hud: CanvasLayer = preload("res://ui/hud/hud.tscn").instantiate()
	_root.add_child(hud)
	await wait_process_frames(3)
	hud.health_bar.set_values(1000.0, 1000.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return is_equal_approx(hud.health_bar.size.x, StatBar.LENGTHS.y), 6.0))
	_hints.set_process(false)
	for pad: bool in [false, true]:
		_hints._using_pad = pad
		for id: StringName in _hints.DONE_ACTIONS:
			_hints._current = id
			_hints._refresh()
			await wait_process_frames(2)
			assert_false(_hints._panel.get_global_rect().intersects(hud.health_bar.get_global_rect()), "%s, pad %s" % [id, pad])
