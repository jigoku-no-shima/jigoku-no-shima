extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const SHRINE := preload("res://levels/map/shrine_checkpoint.gd")
const HUD := preload("res://ui/hud/hud.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")

var _player: Player
var _low: StaticBody3D
var _mid: StaticBody3D
var _high: StaticBody3D


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})
	_player = add_child_autofree(PLAYER_SCENE.instantiate())
	_high = _shrine(&"high", "High", Vector3(0, 40, 0))
	_low = _shrine(&"low", "Low", Vector3(50, 0, 0))
	_mid = _shrine(&"mid", "Mid", Vector3(100, 20, 0))
	await wait_physics_frames(2)


func after_each() -> void:
	get_tree().paused = false
	Missions.load_state({"active": []})


func _shrine(id: StringName, place: String, at: Vector3) -> StaticBody3D:
	var shrine := StaticBody3D.new()
	shrine.set_script(SHRINE)
	shrine.shrine_id = id
	shrine.place_name = place
	shrine.position = at
	return add_child_autofree(shrine)


func _open(from: StaticBody3D) -> Node:
	from.start_travel(_player)
	return _screen_of(from)


func _screen_of(shrine: StaticBody3D) -> Node:
	for child in shrine.get_children():
		if child.has_signal(&"chosen") and not child.is_queued_for_deletion():
			return child
	return null


func _mark(screen: Node, shrine: StaticBody3D) -> Button:
	for mark in screen._marks.get_children():
		if mark.shrine == shrine:
			return mark
	return null


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


func _point(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = Vector2(5, 0)
	motion.screen_relative = Vector2(5, 0)
	get_viewport().push_input(motion, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _arrow(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)
	await get_tree().process_frame
	await get_tree().process_frame


func _middle(mark: Button) -> Vector2:
	return mark.get_global_transform_with_canvas() * (mark.size / 2.0)


func _diamonds(screen: Node) -> Array:
	return screen._marks.get_children().filter(func(mark: Button) -> bool: return mark.selected and mark.marks_choice()).map(func(mark: Button) -> StringName: return mark.shrine.shrine_id)


func _pray(shrines: Array) -> void:
	for shrine in shrines:
		shrine.start_dialogue(_player)


func test_praying_only_heals_and_sets_the_return_point() -> void:
	_pray([_high, _mid])
	_player.stats.take_damage(30.0)
	_low.start_dialogue(_player)
	assert_null(_screen_of(_low), "no map")
	assert_eq(_player.respawn_position(), _low.respawn_spot())
	var full := _player.stats.get_stat(StatNames.MAX_HEALTH)
	assert_true(await wait_until(func() -> bool: return _player.stats.current_health >= full, 3.0))


func test_travel_needs_this_shrine_and_another() -> void:
	assert_false(_low.can_travel(_player))
	_pray([_low])
	assert_false(_low.can_travel(_player), "nowhere to go yet")
	assert_false(_high.can_travel(_player), "not prayed here yet")
	_pray([_high])
	assert_true(_low.can_travel(_player))
	assert_true(_high.can_travel(_player))
	assert_false(_mid.can_travel(_player))


func test_first_prayer_announces_the_shrine_once() -> void:
	var hud: Node = add_child_autofree(HUD.instantiate())
	var banner: Label = hud.get_node("Banner")
	_low.start_dialogue(_player)
	assert_true(banner.visible)
	assert_eq(banner.text, "Shrine unlocked: Low")
	assert_false(get_tree().paused)
	assert_true(await wait_until(func() -> bool: return not banner.visible, 5.0), "fades away")
	_low.start_dialogue(_player)
	assert_false(banner.visible, "only the first time")


func test_the_drop_key_opens_travel_and_the_prompt_says_so() -> void:
	_pray([_high, _low])
	var area: Area3D = _player.get_node("InteractionArea")
	area._nearby.assign([_low])
	area._update_prompt()
	assert_eq(Dialogue.prompt_label.text.count("\n"), 1, "pray and travel")
	assert_string_contains(Dialogue.prompt_label.text, "to travel")
	var press := InputEventAction.new()
	press.action = &"drop"
	press.pressed = true
	area._unhandled_input(press)
	assert_not_null(_screen_of(_low))
	assert_true(get_tree().paused)
	assert_false(Dialogue.prompt_panel.visible)
	_press(&"drop")
	assert_null(_screen_of(_low), "the same key closes")
	assert_true(Dialogue.prompt_panel.visible, "prompt is back")
	await wait_process_frames(1)
	assert_false(get_tree().paused)
	area._nearby.assign([_mid])
	area._update_prompt()
	assert_false(Dialogue.prompt_label.text.contains("travel"), "not unlocked")


func test_marks_here_the_unlocked_and_the_unknown() -> void:
	_pray([_high, _low])
	var screen := _open(_low)
	assert_eq(_mark(screen, _low).text, "Low")
	assert_true(_mark(screen, _low).disabled)
	assert_true(_mark(screen, _low)._caption.visible)
	assert_eq(_mark(screen, _high).text, "High")
	assert_false(_mark(screen, _high).disabled)
	assert_eq(_mark(screen, _mid).text, "???")
	assert_true(_mark(screen, _mid).disabled)
	assert_eq(_mark(screen, _mid).focus_mode, Control.FOCUS_NONE)
	assert_eq(screen._status.text, "2 of 3 shrines unlocked")
	assert_eq(screen._selected, _mark(screen, _high), "the only choice starts selected")


func test_pressing_a_mark_moves_the_player_and_their_return_point() -> void:
	_pray([_high, _low])
	var screen := _open(_low)
	_player.set_physics_process(false)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_mark(screen, _high).pressed.emit()
	assert_true(get_tree().paused, "safe until the fade covers them")
	var arrived := func() -> bool: return _player.global_position.distance_to(_high.respawn_spot()) < 0.1
	assert_true(await Fixtures.wait_for(get_tree(), arrived, 3.0))
	assert_eq(_player.respawn_position(), _high.respawn_spot())
	await wait_process_frames(2)
	assert_false(get_tree().paused)
	assert_eq(_low.get_child_count(), 2, "cover still fading in")
	await wait_seconds(0.9)
	assert_eq(_low.get_child_count(), 1, "cover gone")


func test_accept_travels_to_the_selected_shrine() -> void:
	_pray([_high, _low])
	var screen := _open(_low)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = pressed
		get_viewport().push_input(key)
	assert_true(screen._leaving)
	_press(&"ui_cancel")
	assert_not_null(_screen_of(_low), "no closing once on the way")


func test_clicking_a_gate_travels_there() -> void:
	_pray([_high, _low, _mid])
	_high.position = Vector3(346.5, 42.3, 218.6)
	_mid.position = Vector3(136.6, 12.93, 310.6)
	_low.position = Vector3(217.5, 4.592, 357.3)
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	if gut_layer != null:
		gut_layer.hide()
	var screen := _open(_low)
	assert_eq(screen._selected, _mark(screen, _mid), "nearest first")
	await Fixtures.wait_for(get_tree(), func() -> bool: return screen._screen.modulate.a == 1.0, 2.0)
	var mark := _mark(screen, _high)
	var at: Vector2 = mark.get_global_transform_with_canvas() * Vector2(mark.size.x / 2.0, -12.0)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
	assert_true(screen._leaving)
	assert_eq(screen._selected, mark)
	if gut_layer != null:
		gut_layer.show()


func test_the_diamond_follows_the_mouse_and_stays_for_keys() -> void:
	_pray([_high, _low, _mid])
	_high.position = Vector3(346.5, 42.3, 218.6)
	_mid.position = Vector3(136.6, 12.93, 310.6)
	_low.position = Vector3(217.5, 4.592, 357.3)
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	if gut_layer != null:
		gut_layer.hide()
	var screen := _open(_low)
	await Fixtures.wait_for(get_tree(), func() -> bool: return screen._screen.modulate.a == 1.0, 2.0)
	var high := _middle(_mark(screen, _high))
	var mid := _middle(_mark(screen, _mid))
	assert_eq(_diamonds(screen), [&"mid"], "opened with a key: on the chosen place")
	await _point(Vector2(20, 20))
	assert_eq(_diamonds(screen), [], "the mouse is over no place")
	await _point(high)
	assert_eq(_diamonds(screen), [&"high"], "over a place")
	await _point(Vector2(30, 20))
	assert_eq(_diamonds(screen), [], "left it")
	assert_eq(screen._selected, _mark(screen, _high), "still the chosen place")
	await _arrow(KEY_LEFT)
	assert_eq(_diamonds(screen), [&"mid"], "keys bring it back")
	await _point(Vector2(20, 20))
	assert_eq(_diamonds(screen), [], "the mouse takes over")
	await _point(high)
	await _arrow(KEY_LEFT)
	assert_eq(_diamonds(screen), [&"mid"], "keys win over a resting mouse")
	await _point(high + Vector2(2, 0))
	assert_eq(_diamonds(screen), [&"high"], "a nudge picks the place under the mouse")
	await _point(mid)
	assert_eq(_diamonds(screen), [&"mid"])
	if gut_layer != null:
		gut_layer.show()


func test_the_map_burns_open_and_ends_whole() -> void:
	_pray([_high, _low])
	var screen := _open(_low)
	assert_eq(screen._painting.get_shader_parameter(&"open"), 0.0)
	assert_eq(screen._marks.modulate.a, 0.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return screen._painting.get_shader_parameter(&"open") == 1.0, 3.0))
	assert_eq(screen._marks.modulate.a, 1.0)
	assert_eq(screen._screen.modulate.a, 1.0)
	assert_eq(screen._column.offset_transform_position, Vector2.ZERO)


func test_quick_open_and_close_never_leaves_the_game_paused() -> void:
	_pray([_high, _low])
	for frames in [0, 1, 5, 20]:
		for action: StringName in [&"ui_cancel", &"drop"]:
			_open(_low)
			for i in frames:
				await get_tree().process_frame
			_press(action)
			await get_tree().process_frame
			await get_tree().process_frame
			assert_null(_screen_of(_low))
			assert_false(get_tree().paused, "%s after %d frames" % [action, frames])


func test_travel_chosen_while_the_map_still_opens_arrives() -> void:
	_pray([_high, _low])
	_player.set_physics_process(false)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for frames in [0, 3, 15]:
		_player.global_position = _low.respawn_spot()
		var screen := _open(_low)
		for i in frames:
			await get_tree().process_frame
		await _arrow(KEY_ENTER)
		assert_true(screen._leaving, "taken after %d frames" % frames)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _screen_of(_low) == null, 3.0))
		assert_lt(_player.global_position.distance_to(_high.respawn_spot()), 0.1)
		await get_tree().process_frame
		assert_false(get_tree().paused)


func test_closing_moves_nobody() -> void:
	_pray([_high, _low])
	for action: StringName in [&"ui_cancel", &"drop"]:
		var screen := _open(_low)
		var at := _player.global_position
		_press(action)
		assert_false(screen.visible)
		assert_eq(_player.global_position, at)
		assert_eq(_player.respawn_position(), _low.respawn_spot())
		await wait_process_frames(2)
		assert_false(get_tree().paused)


func test_scene_ending_with_the_map_open_unpauses() -> void:
	_pray([_high, _low])
	_open(_low)
	assert_true(get_tree().paused)
	_low.free()
	assert_false(get_tree().paused)


func test_every_unlocked_shrine_is_reachable_by_direction() -> void:
	var spots := {
		&"village": Vector3(217.5, 4.592, 357.3), &"forest": Vector3(136.6, 12.93, 310.6), &"pass": Vector3(311, 22.19, 324.5),
		&"cave": Vector3(346.5, 42.3, 218.6), &"summit_path": Vector3(231.463, 59.02, 133.767),
	}
	var shrines := {}
	for id: StringName in spots:
		shrines[id] = _shrine(id, String(id), spots[id])
	var ids: Array = spots.keys()
	for from: StringName in ids:
		for bits in range(1, 32):
			var places: Array[Node] = []
			for i in ids.size():
				if bits & (1 << i) and ids[i] != from:
					places.append(shrines[ids[i]])
			if places.is_empty():
				continue
			var screen: Node = load("res://ui/travel/travel_screen.tscn").instantiate()
			add_child(screen)
			screen.open(shrines[from], places, Array(shrines.values(), TYPE_OBJECT, &"Node", null), false)
			var seen: Array = [screen._selected]
			for mark: Button in seen:
				for side in 4:
					var next: Node = mark.get_node(mark.get_focus_neighbor(side))
					if next not in seen:
						seen.append(next)
			assert_eq(seen.size(), places.size(), "from %s to %s" % [from, places.map(func(place: Node) -> StringName: return place.shrine_id)])
			screen.free()


func test_the_hint_names_the_remapped_key() -> void:
	_pray([_high, _low])
	var before := InputMap.action_get_events(&"drop")
	InputMap.action_erase_events(&"drop")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	InputMap.action_add_event(&"drop", key)
	var screen := _open(_low)
	assert_string_contains(screen._hint.text, "J or Escape to close")
	InputMap.action_erase_events(&"drop")
	for event in before:
		InputMap.action_add_event(&"drop", event)
	screen._using_pad = true
	screen._show_hint()
	assert_string_contains(screen._hint.text, "A to travel")
	assert_string_ends_with(screen._hint.text, "   B to close")


func test_no_travel_while_leading_someone_home() -> void:
	_pray([_high, _low])
	assert_true(_low.can_travel(_player))
	Missions.load_state({"active": ["find_joen"]})
	Missions.talked_to(&"joen")
	assert_true(Missions.is_escort_active())
	assert_false(_low.can_travel(_player))


func test_dying_during_the_fade_cancels_the_trip() -> void:
	_pray([_high, _low])
	var screen := _open(_low)
	_mark(screen, _high).pressed.emit()
	_player.stats.take_damage(9999.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _screen_of(_low) == null, 3.0))
	assert_eq(_player.respawn_position(), _low.respawn_spot())


func test_prayed_shrines_are_saved() -> void:
	_pray([_high, _low])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_player.save_state()))
	_player.load_state({})
	assert_false(_player.has_prayed_at(&"high"))
	_player.load_state(saved)
	assert_true(_player.has_prayed_at(&"high"))
	assert_true(_player.has_prayed_at(&"low"))


func test_an_old_save_keeps_its_last_shrine() -> void:
	var spot: Vector3 = _high.respawn_spot()
	_player.load_state({"checkpoint": [spot.x, spot.y, spot.z]})
	_low.start_dialogue(_player)
	var screen := _open(_low)
	assert_false(_mark(screen, _high).disabled)
	assert_eq(_mark(screen, _mid).text, "???")


func test_every_map_shrine_has_its_own_id_and_name() -> void:
	var map: Node = load("res://levels/map/map.tscn").instantiate()
	var ids := {}
	var names := {}
	for node in map.find_children("*", "StaticBody3D", true, false):
		if node.get_script() == SHRINE:
			assert_ne(node.shrine_id, &"", String(node.name))
			assert_ne(node.place_name, "", String(node.name))
			ids[node.shrine_id] = true
			names[node.place_name] = true
	map.free()
	assert_eq(ids.size(), 5)
	assert_eq(names.size(), 5)
