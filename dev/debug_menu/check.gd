extends Node

const Places := preload("res://dev/debug_menu/places.gd")
const Story := preload("res://dev/debug_menu/story_state.gd")
const WAYS: Array[StringName] = [&"forward", &"back", &"left", &"right"]

var _debug: Node
var _bad := 0


func _ready() -> void:
	_debug = (load("res://dev/debug_menu/debug_game.tscn") as PackedScene).instantiate()
	add_child(_debug)
	await _wait_ready()
	var part := OS.get_environment("PART")
	if part.begins_with("story"):
		await _check_story(int(part.right(1)))
	if part == "places":
		await _check_places()
	if part == "cheats":
		await _check_cheats()
	if part.begins_with("boss"):
		await _check_boss(Places.BOSSES[int(part.right(1))])
	_expect(Save.active_slot == 0 and not DirAccess.dir_exists_absolute("user://saves"), "no save written")
	print("CHECK DONE %s, %d bad" % [part, _bad])
	get_tree().quit()


func _expect(good: bool, what: String) -> void:
	if not good:
		_bad += 1
	print("%s %s" % ["ok" if good else "BAD", what])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait_ready() -> void:
	for i in 3:
		await get_tree().process_frame
	while not _debug.ready_to_play:
		await get_tree().process_frame


func _go(mission: StringName, step: int, phase := 1) -> void:
	_debug.start(mission, step, phase)
	await _wait_ready()


func _check_story(third: int) -> void:
	var stops: Array[Array] = []
	for id: StringName in Story.MAIN + Story.SIDE.keys():
		for i in Missions.get_mission(id).steps.size():
			stops.append([id, i])
	stops.append([&"", 0])
	for at in range(third, stops.size(), 3):
		var stop := stops[at]
		var name := "%s/%d" % stop
		await _go(stop[0], stop[1])
		var player: Player = _debug.player
		var from := player.global_position
		if stop[0] != &"":
			_expect(stop[0] in Missions.active() and Missions.step_number(stop[0]) == stop[1], "%s is the step, not %d" % [name, Missions.step_number(stop[0])])
			_expect(Missions.active().size() == (2 if stop[0] in Story.SIDE else 1), "%s active %s" % [name, Missions.active()])
		var target: Node3D = _debug.game.get_node(^"Waypoint").find_target(Missions.current_step(stop[0])) if stop[0] != &"" else null
		var away := target.global_position.distance_to(from) if target != null else -1.0
		await _frames(60)
		_expect(stop[0] == &"" or target != null, "%s has a target" % name)
		_expect(player.is_on_floor() and player.global_position.distance_to(from) < 1.5, "%s stands, moved %.1f" % [name, player.global_position.distance_to(from)])
		_expect(not Dialogue.active, "%s no box open" % name)
		_expect(await _can_walk(), "%s can walk" % name)
		var bosses := []
		for row in Places.BOSSES:
			if _debug.find_boss(row[1]) != null:
				bosses.append(row[1])
		print("STOP %s target %s at %.1f m, bag %s, coins %d, bosses %s, wall %s, shield/worn %s" % [name, target.name if target != null else "-", away, _bag(), Money.balance, bosses, _debug.game.has_node(^"Map/Forest/ThornWall"), player.save_state()["equipped"]])


func _bag() -> Dictionary:
	var bag := {}
	for item in Items.all():
		if Inventory.count(item.id) > 0:
			bag[String(item.id)] = Inventory.count(item.id)
	return bag


func _can_walk() -> bool:
	var player: Player = _debug.player
	for way in WAYS:
		var from := player.global_position
		Input.action_press(way)
		await _frames(25)
		Input.action_release(way)
		await _frames(5)
		if Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length() > 0.6:
			return true
	return false


func _check_places() -> void:
	await _go(&"", 0)
	for area in Places.PLACES:
		for place in area[1]:
			await _debug.travel(place[1], place[2])
			var player: Player = _debug.player
			var from := player.global_position
			await _frames(40)
			_expect(player.is_on_floor() and player.global_position.distance_to(from) < 1.5 and from.distance_to(place[1]) < 3.0, "%s stands, %.1f from its spot" % [place[0], from.distance_to(place[1])])
			_expect(await _can_walk(), "%s can walk" % place[0])


func _check_cheats() -> void:
	await _go(&"tetsus_charm", 0)
	var player: Player = _debug.player
	_debug.set_cheat(&"no_death", true)
	player.hurtbox.take_hit(5000.0, player.global_position + Vector3.RIGHT, true)
	await _frames(40)
	_expect(player.is_alive() and player.stats.current_health == player.stats.get_stat(StatNames.MAX_HEALTH), "cannot die")
	_debug.set_cheat(&"stamina", true)
	player.stats.try_spend_stamina(90.0)
	await _frames(3)
	_expect(player.stats.current_stamina == player.stats.get_stat(StatNames.MAX_STAMINA), "endless stamina")
	_debug.set_cheat(&"fly", true)
	var from := player.global_position
	Input.action_press(&"jump")
	await _frames(60)
	Input.action_release(&"jump")
	_expect(absf(player.global_position.y - from.y - _debug.fly_speed) < 1.0, "flies up %.1f" % (player.global_position.y - from.y))
	var high := player.global_position
	await _frames(60)
	_expect(player.global_position.distance_to(high) < 0.01, "hangs in the air")
	Input.action_press(&"dodge")
	await _frames(240)
	Input.action_release(&"dodge")
	_expect(player.global_position.y < from.y - 5.0, "flies through the ground")
	_debug.menu.open()
	_expect(get_tree().paused, "menu pauses")
	_debug.menu.close()
	_expect(not get_tree().paused, "menu unpauses")
	_debug.set_cheat(&"fly", false)
	await _frames(60)
	_expect(player.is_on_floor() and absf(player.global_position.y - from.y) < 3.0, "lands on the ground again")
	_expect(await _can_walk(), "walks after flying")
	await _go(&"splinter", 0)
	player = _debug.player
	_debug.set_cheat(&"no_enemies", true)
	_expect(not _debug.game.get_node(^"Map/Enemies").visible, "no enemies")
	_debug.set_cheat(&"no_enemies", false)
	for hour: float in [0.0, 5.5, 12.0, 18.5]:
		_debug.set_hour(hour)
		_expect(absf(angle_difference(_debug.hour() / 24.0 * TAU, hour / 24.0 * TAU)) < 0.01, "clock says %.2f for %.2f" % [_debug.hour(), hour])
	_debug.set_cheat(&"clock", true)
	var time: float = _debug.hour()
	await _frames(60)
	_expect(_debug.hour() == time, "clock stands still")
	_debug.set_cheat(&"clock", false)
	await _frames(30)
	_expect(_debug.hour() != time, "clock runs")
	_debug.set_speed(0.5)
	_expect(Engine.time_scale == 0.5, "half speed")
	_debug.set_speed(1.0)
	_debug.look_around()
	await _frames(5)
	_expect(get_tree().paused and get_viewport().get_camera_3d() == _debug._camera, "frozen with free camera")
	_debug.stop_looking()
	_expect(not get_tree().paused and get_viewport().get_camera_3d() == player.camera, "back from the free camera")
	for i in _debug.menu.TABS.size():
		_debug.menu.open()
		_debug.menu._show_tab(i)
		await _frames(3)
		_debug.menu.close()
	await _check_keys()
	var given := 0
	for item in Items.all():
		var had := Inventory.count(item.id)
		_debug.menu._give(item)
		given += int(Inventory.count(item.id) == had + 1)
	print("INFO gave %d of %d items before the bag was full" % [given, Items.all().size()])
	_debug.keep_bag = true
	var bag := _bag()
	await _go(&"the_seal", 0)
	var after := _bag()
	var lost := bag.keys().filter(func(id: String) -> bool: return Items.get_item(id).category != ItemData.Category.MISSION and after.get(id, 0) < bag[id])
	_expect(lost.is_empty(), "kept items, lost %s" % [lost])
	_debug.keep_bag = false


func _press(key: Key, letter := "") -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		if letter != "":
			event.unicode = letter.unicode_at(0)
		Input.parse_input_event(event)
		await _frames(2)


func _click(button: Button) -> void:
	var at := get_viewport().get_screen_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)


func _check_keys() -> void:
	var menu: CanvasLayer = _debug.menu
	await _press(KEY_F1)
	_expect(menu.is_open() and get_tree().paused, "F1 opens")
	await _click(menu._tabs[4])
	_expect(menu._tab == 4, "click changes the tab")
	for letter in "jima":
		await _press(OS.find_keycode_from_string(letter.to_upper()), letter)
	await _press(KEY_TAB)
	_expect(menu._search == "jima", "typed %s" % menu._search)
	var screens := ["InventoryScreen", "MissionScreen", "IslandMap", "PauseMenu", "Shop"].filter(func(name: String) -> bool: return _debug.game.get_node(name).visible)
	_expect(screens.is_empty(), "no game screen opened, %s" % [screens])
	await _click(menu._tabs[0])
	await _click(menu._page.get_child(0))
	_expect(_debug.cheats[&"fly"], "click turns flying on")
	await _press(KEY_ESCAPE)
	_expect(not menu.is_open() and not get_tree().paused and not _debug.game.get_node(^"PauseMenu").visible, "Escape closes only the menu")
	_debug.set_cheat(&"fly", false)
	await _frames(60)
	await _press(KEY_J)
	_expect(_debug.game.get_node(^"MissionScreen").visible, "the game's own keys work again")
	await _press(KEY_F1)
	_expect(menu.is_open() and _debug.busy_reason() != "", "opens over another screen and says so")
	await _press(KEY_F1)
	_expect(get_tree().paused and _debug.game.get_node(^"MissionScreen").visible, "leaves that screen as it was")
	await _press(KEY_ESCAPE)
	await _frames(5)
	_expect(not get_tree().paused, "that screen closes normally")


func _check_boss(row: Array) -> void:
	_debug.set_cheat(&"no_death", true)
	for phase in [2, 3]:
		await _go(row[2], row[3], phase)
		var boss: Boss = _debug.find_boss(row[1])
		_expect(boss != null, "%s is there" % row[0])
		if boss == null:
			continue
		_debug.player.global_position = boss.global_position + (_debug.player.global_position - boss.global_position).limit_length(5.0) + Vector3.UP * 0.3
		for i in 120:
			await _frames(30)
			if boss.get(&"phase") == phase:
				print("INFO %s phase %d after %.1f s" % [row[0], phase, i * 0.5])
				break
		_expect(boss.get(&"phase") == phase, "%s phase %d, wanted %d, state %s" % [row[0], boss.get(&"phase"), phase, boss.state_machine.current_state.name])
	_expect(_debug.is_in_fight(row[1]), "%s in fight" % row[0])
	if not _debug.is_in_fight(row[1]):
		return
	var mission: StringName = row[2]
	var step: int = row[3]
	_debug.beat_boss(row[1])
	for i in 60:
		await _frames(30)
		if not get_tree().paused and Missions.step_number(mission) != step and not _debug.game.get_node(^"Cutscene").is_playing():
			break
		if Dialogue.active:
			Dialogue._choose(0)
	_expect(Missions.step_number(mission) != step or Missions.is_done(mission), "%s beaten counts" % row[0])
	for i in 40:
		await _frames(30)
		if Dialogue.active:
			print("INFO %s box: %s / %s" % [row[0], Dialogue.speaker_label.text, Dialogue.text_label.text])
			Dialogue._choose(0)
		elif not get_tree().paused and not _debug.game.get_node(^"Cutscene").is_playing() and i > 6:
			break
	print("INFO %s after: paused %s, state %s, talking %s, floor %s, at %s" % [row[0], get_tree().paused, _debug.player.state_machine.current_state.name, _debug.player.is_talking, _debug.player.is_on_floor(), _debug.player.global_position])
	_expect(not get_tree().paused and await _can_walk(), "%s after the ending he can walk" % row[0])
