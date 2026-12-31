extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const SCREEN_SCENE := preload("res://ui/death_screen/death_screen.tscn")
const PAUSE_SCENE := preload("res://menu/pause_menu.tscn")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const MISSIONS_SCENE := preload("res://systems/missions/mission_screen.tscn")
const AUTOSAVE_SCENE := preload("res://ui/autosave/autosave.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")

var _root: Node3D
var _player: Player
var _screen: CanvasLayer
var _covered_at_respawn: Array[bool] = []


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_root.add_child(body)
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)
	_screen = SCREEN_SCENE.instantiate()
	_root.add_child(_screen)
	await wait_physics_frames(2)
	_covered_at_respawn.clear()
	_player.respawned.connect(func() -> void: _covered_at_respawn.append(_screen.covered))


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_gut_layer(true)
	Dialogue.hide_dialogue()
	Missions.load_state({"active": []})
	Money.set_balance(0)


func after_all() -> void:
	Money.set_balance(0)


func _kill() -> void:
	_player.stats.take_damage(_player.stats.get_stat(StatNames.MAX_HEALTH))


func _press(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	await _tap(press)


func _tap(press: InputEvent) -> void:
	var release := press.duplicate()
	release.pressed = false
	for event: InputEvent in [press, release]:
		Input.parse_input_event(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(cond: Callable, seconds: float) -> bool:
	return await Fixtures.wait_for(get_tree(), cond, seconds)


func _gut_layer(shown: bool) -> void:
	(get_tree().root.find_child("GutLayer", true, false) as CanvasLayer).visible = shown


func _button() -> Button:
	return _screen.get_node(^"Screen/Column/WakeUp")


func _offered() -> bool:
	return _screen._waiting


func _gone() -> bool:
	return not _shown()


func _state() -> StringName:
	return _player.state_machine.current_state.name


func _die() -> void:
	_kill()
	assert_true(await _until(_offered, 4.0), "button offered")


func _assert_awake() -> void:
	assert_true(await _until(_gone, 2.0), "screen cleared")
	assert_false(get_tree().paused, "world runs")
	assert_false(_player.is_talking)
	assert_false(_player.hurtbox.ignores_hits)
	assert_eq(_state(), &"Idle")
	assert_false(_screen.covered)
	assert_eq(_covered_at_respawn, [true] as Array[bool], "respawned once, under cover")


func _shown() -> bool:
	return _screen.get_node(^"Screen").visible


func test_death_shows_the_coins_lost() -> void:
	Money.set_balance(100)
	_kill()
	assert_true(_shown())
	assert_eq(Money.balance, 75)
	assert_eq(_player.last_coin_loss, 25)
	var coins: Label = _screen.get_node(^"Screen/Column/Coins")
	assert_true(coins.visible)
	assert_eq(coins.text, "Lost 25 coins")


func test_no_coin_line_when_nothing_was_lost() -> void:
	Money.set_balance(3)
	_kill()
	assert_true(_shown())
	assert_eq(Money.balance, 3)
	assert_false(_screen.get_node(^"Screen/Column/Coins").visible)


func test_one_coin_reads_singular() -> void:
	Money.set_balance(4)
	_kill()
	assert_eq(_screen.get_node(^"Screen/Column/Coins").text, "Lost 1 coin")


func test_without_a_shrine_the_player_returns_to_the_shore() -> void:
	_kill()
	assert_eq(_screen.get_node(^"Screen/Column/Place").text, "You return to the shore")


func test_after_praying_the_player_returns_to_the_shrine() -> void:
	_player.set_checkpoint(Vector3(3, 0.05, 3))
	_kill()
	assert_eq(_screen.get_node(^"Screen/Column/Place").text, "You return to the last shrine you prayed at")


func test_respawns_under_cover_and_stays_until_woken() -> void:
	_player.set_checkpoint(Vector3(5, 0.5, 0))
	_kill()
	assert_false(_screen.covered, "not covered at the moment of death")
	assert_true(await _until(func() -> bool: return _covered_at_respawn.size() > 0, 3.0), "respawned")
	assert_true(await _until(_offered, 2.0))
	var rest := _player.global_position
	assert_lt(rest.distance_to(Vector3(5, 0, 0)), 0.1, "landed at the checkpoint")
	assert_true(_player.is_on_floor())
	Engine.time_scale = 20.0
	var waited := 0.0
	while waited < 60.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	Engine.time_scale = 1.0
	assert_true(_shown())
	assert_true(_screen.covered)
	assert_true(_offered())
	assert_eq(_player.global_position, rest, "at rest")
	assert_eq(_player.stats.current_health, _player.stats.get_stat(StatNames.MAX_HEALTH))
	await _press(&"ui_accept")
	await _assert_awake()


func test_button_sits_clear_of_the_centered_pointer() -> void:
	await _die()
	var view := get_viewport().get_visible_rect()
	var rect := _button().get_global_rect()
	assert_false(rect.grow(12.0).has_point(view.get_center()), "a click where the pointer appears misses: %s" % rect)
	assert_true(view.encloses(rect))
	assert_almost_eq(rect.get_center().x, view.get_center().x, 1.0, "centered")


func test_a_click_wakes() -> void:
	await _die()
	_gut_layer(false)
	await _frames(20)
	for at: Vector2 in [Vector2(20, 20), _button().get_global_rect().get_center()]:
		assert_true(_offered(), "still waiting before the click at %s" % at)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = at
		click.global_position = at
		get_viewport().push_input(click)
		var release := click.duplicate()
		release.pressed = false
		get_viewport().push_input(release)
	assert_false(_offered(), "woke")
	await _assert_awake()


func test_keys_and_pad_wake(event: InputEvent = use_parameters([_key(KEY_SPACE), _key(KEY_ENTER), _pad(JOY_BUTTON_A)])) -> void:
	await _die()
	await _tap(event)
	assert_false(_offered(), "woke")
	await _assert_awake()


func test_a_key_still_wakes_after_the_mouse_dropped_the_highlight() -> void:
	await _die()
	_button().release_focus()
	await _press(&"ui_accept")
	assert_true(_button().has_focus(), "first press highlights, as in the other menus")
	await _press(&"ui_accept")
	await _assert_awake()


func test_presses_before_the_button_never_skip() -> void:
	_gut_layer(false)
	_kill()
	var presses := 0
	while not _offered() and presses < 5000:
		presses += 1
		for action: StringName in [&"attack", &"ui_accept"]:
			for pressed: bool in [true, false]:
				var event := InputEventAction.new()
				event.action = action
				event.pressed = pressed
				get_viewport().push_input(event)
		await get_tree().process_frame
	assert_gt(presses, 5)
	assert_gt(_screen._time, 1.8, "a beat to read first")
	await _frames(30)
	assert_true(_offered(), "none of them woke")
	await _press(&"attack")
	await _press(&"ui_cancel")
	assert_true(_offered(), "neither do attack and cancel")
	await _press(&"ui_accept")
	await _assert_awake()


func test_a_key_held_since_before_death_never_wakes() -> void:
	var held := _key(KEY_SPACE)
	Input.parse_input_event(held)
	await _die()
	var echo := held.duplicate() as InputEventKey
	echo.echo = true
	Input.parse_input_event(echo)
	await _frames(2)
	var release := held.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(3)
	assert_true(_offered())


func test_nothing_moves_or_hurts_the_player_until_the_screen_is_gone() -> void:
	var enemy: Enemy = GAKI.instantiate()
	enemy.position = Vector3(12, 0, 0)
	_root.add_child(enemy)
	_player.set_checkpoint(Vector3(10, 0.05, 0))
	_kill()
	assert_true(await _until(func() -> bool: return _covered_at_respawn.size() > 0, 3.0))
	await _frames(2)
	var full := _player.stats.get_stat(StatNames.MAX_HEALTH)
	var hits := 0
	var woken := false
	while _shown():
		enemy.hitbox._targets_hit.clear()
		enemy.hitbox.strike(_player.hurtbox)
		hits += 1
		Input.action_press(&"forward")
		if not woken:
			_press(&"jump")
		if _offered():
			woken = true
			_screen._wake.pressed.emit()
		assert_eq(_state(), &"Talk")
		await get_tree().process_frame
	Input.action_release(&"forward")
	assert_gt(hits, 20)
	assert_eq(_player.stats.current_health, full, "unhurt")
	assert_lt(_player.global_position.distance_to(Vector3(10, 0, 0)), 0.3, "never walked off")
	enemy.hitbox._targets_hit.clear()
	enemy.hitbox.strike(_player.hurtbox)
	assert_lt(_player.stats.current_health, full, "hits land again once it is gone")


func test_the_world_stands_still_while_waiting() -> void:
	var enemy: Enemy = GAKI.instantiate()
	enemy.position = Vector3(6, 0, 0)
	_root.add_child(enemy)
	var autosave := AUTOSAVE_SCENE.instantiate()
	_root.add_child(autosave)
	await _die()
	await _frames(2)
	var at := enemy.global_position
	var clock: float = autosave._since_save
	Engine.time_scale = 20.0
	await _frames(60)
	Engine.time_scale = 1.0
	assert_eq(enemy.global_position, at)
	assert_eq(autosave._since_save, clock, "autosave clock holds")
	_screen._wake.pressed.emit()
	await _assert_awake()
	assert_gt(autosave._since_save, clock)


func test_the_boss_is_reset_before_the_button_shows() -> void:
	var boss: ArenaBoss = MEZU.instantiate()
	boss.position = Vector3(5, 0, 0)
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 9.0
	cylinder.height = 6.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	boss.arena = arena
	_root.add_child(boss)
	await wait_physics_frames(5)
	_player.set_checkpoint(Vector3(-18, 0.05, 0))
	boss.stats.take_damage(40.0)
	boss.global_position = Vector3(2, 0, 2)
	await _die()
	for i in 2:
		assert_lt(boss.global_position.distance_to(Vector3(5, 0, 0)), 0.1, "at its spawn")
		assert_eq(boss.stats.current_health, boss.stats.get_stat(StatNames.MAX_HEALTH))
		assert_eq(boss.state_machine.current_state.name, &"Idle")
		if i == 0:
			_screen._wake.pressed.emit()
			await _assert_awake()


func test_pause_menu_and_other_screens_around_it() -> void:
	var pause: CanvasLayer = PAUSE_SCENE.instantiate()
	var bag: CanvasLayer = BAG_SCENE.instantiate()
	var missions: CanvasLayer = MISSIONS_SCENE.instantiate()
	for screen: Node in [bag, missions, pause]:
		_root.add_child(screen)
	_root.move_child(_screen, -1)
	_kill()
	await _press(&"inventory")
	await _press(&"missions")
	assert_false(bag.visible or missions.visible, "no bag or missions while dead")
	await wait_seconds(0.8)
	pause.open()
	assert_true(pause.visible)
	var time: float = _screen._time
	await _frames(30)
	assert_eq(_screen._time, time, "the screen waits under the pause menu")
	pause.close()
	assert_true(await _until(_offered, 4.0), "then goes on")
	await _press(&"pause")
	await _press(&"inventory")
	await _press(&"missions")
	pause._on_focus_lost()
	pause.open()
	await _frames(3)
	assert_false(pause.visible or bag.visible or missions.visible, "nothing opens over it")
	assert_true(_offered())
	assert_true(get_tree().paused)
	_screen._wake.pressed.emit()
	await _frames(3)
	pause.open()
	await _frames(60)
	assert_true(_shown(), "waits mid-fade too")
	pause.close()
	await _assert_awake()
	await _press(&"pause")
	assert_true(pause.visible, "opens again after")


func test_mission_popups_wait_for_the_player_to_wake() -> void:
	Missions.notice("Something happened")
	_kill()
	assert_true(await _until(_offered, 4.0))
	assert_true(Missions.has_popups())
	assert_false(Dialogue.active)
	_screen._wake.pressed.emit()
	assert_true(await _until(_gone, 2.0))
	assert_true(await _until(func() -> bool: return Dialogue.active, 1.0), "then it shows")
	Dialogue.hide_dialogue()
	Dialogue.choice_made.emit(0)


func test_dying_again_later_shows_it_again() -> void:
	await _die()
	assert_true(await Fixtures.wake_up(get_tree()))
	await wait_seconds(0.2)
	_kill()
	assert_true(_shown())
	assert_eq(_button().modulate.a, 0.0)
	assert_true(await Fixtures.wake_up(get_tree()))
	assert_eq(_covered_at_respawn, [true, true] as Array[bool])


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	return press


func test_no_screen_when_the_player_is_not_dead() -> void:
	_player.stats.take_damage(1.0)
	_player.respawn()
	await wait_seconds(0.8)
	assert_false(_shown())
	assert_false(_screen.covered)
