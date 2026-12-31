extends GutTest

const CAGE := preload("res://assets/cave/prison_cage.tscn")
const TOP_CAGE := preload("res://assets/cave/prison_cage_top.tscn")
const Release := preload("res://assets/cave/spirit_release.gd")
const CAGES := preload("res://levels/map/spirit_cages.gd")
const ONIBI := preload("res://assets/cave/onibi.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const WAYPOINT := preload("res://ui/waypoint/waypoint.tscn")
const MAP := preload("res://levels/map/map.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const FREEING := {"active": ["caged_spirits"], "done": ["warden"]}
const SPOTS: Array[float] = [0.0, 10.0, 20.0, 30.0, 40.0]

var _root: Node3D
var _cages: Node3D
var _player: Player


func before_each() -> void:
	Missions.load_state({"active": []})
	_build()


func after_each() -> void:
	Engine.time_scale = 1.0
	if Dialogue.active:
		Dialogue.choice_made.emit(0)
		Dialogue.hide_dialogue()
	get_tree().paused = false
	if is_instance_valid(_root):
		_root.free()
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Money.load_state({})


func _build(cage_scene: PackedScene = CAGE) -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = Node3D.new()
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0, 1.8)
	_root.add_child(_player)
	_cages = Node3D.new()
	_cages.set_script(CAGES)
	for i in SPOTS.size():
		var spirit := ONIBI.instantiate()
		spirit.position = Vector3(SPOTS[i], 0, 0)
		_root.add_child(spirit)
		var cage := cage_scene.instantiate()
		cage.name = "Cage%d" % i
		cage.position = Vector3(SPOTS[i], 0, 0)
		cage.spirit = spirit
		_cages.add_child(cage)
	_root.add_child(_cages)
	add_child(_root)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _cage(i: int) -> StaticBody3D:
	return _cages.get_child(i)


func _free_spirit(i: int) -> void:
	Engine.time_scale = 5.0
	_cage(i).start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cage(i).is_open, 5.0), "cage %d opens" % i)
	Engine.time_scale = 1.0


func _release(i: int) -> Release:
	for child in _cage(i).get_children():
		if child is Release:
			return child
	return null


func _door_turn(i: int, path: NodePath) -> Vector3:
	return (_cage(i).get_node(path) as Node3D).rotation_degrees


func _press_interact() -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	get_viewport().push_input(press)


func test_five_freed_spirits_finish_it() -> void:
	Missions.load_state(FREEING)
	var coins := Money.balance
	for i in 5:
		assert_true(&"caged_spirits" in Missions.active(), "still active after %d" % i)
		assert_eq(Missions.progress(&"caged_spirits"), i)
		await _free_spirit(i)
	assert_true(Missions.is_done(&"caged_spirits"))
	assert_true(&"the_summit" in Missions.active())
	assert_eq(Money.balance - coins, 100)


func test_warden_leads_to_the_cages() -> void:
	Missions.load_state({"active": ["warden"], "done": ["the_seal"]})
	Missions.defeated(&"gozu")
	assert_true(Missions.is_done(&"warden"))
	assert_true(&"caged_spirits" in Missions.active())
	assert_false(&"the_summit" in Missions.active())


func test_prompt_shows_only_while_wanted_and_shut() -> void:
	await wait_physics_frames(5)
	assert_false(Dialogue.prompt_panel.visible, "no prompt before the mission")
	Missions.load_state(FREEING)
	_player.get_node(^"InteractionArea")._update_prompt()
	assert_true(Dialogue.prompt_panel.visible)
	assert_string_contains(Dialogue.prompt_label.text, "to free the spirit")
	_press_interact()
	assert_false(Dialogue.prompt_panel.visible, "no prompt while it opens")
	assert_false(_cage(0).is_interactable())
	Engine.time_scale = 5.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cage(0).is_open, 5.0))
	_player.get_node(^"InteractionArea")._update_prompt()
	assert_false(Dialogue.prompt_panel.visible, "no prompt once open")


func test_a_leaving_spirit_blocks_nobody() -> void:
	Missions.load_state(FREEING)
	var spirit := _cage(0).spirit as StaticBody3D
	assert_eq(spirit.collision_layer & 1, 1)
	_cage(0).start_dialogue(_player)
	assert_eq(spirit.collision_layer, 0)


func test_open_cages_stay_open_after_loading() -> void:
	Missions.load_state(FREEING)
	await _free_spirit(1)
	await _free_spirit(3)
	_cage(4).start_dialogue(_player)
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"missions": Missions.save_state(), "cages": _cages.save_state()}))
	assert_eq(saved["cages"]["open"], ["Cage1", "Cage3"], "one still opening is saved shut")
	_build()
	Missions.load_state(saved["missions"])
	_cages.load_state(saved["cages"])
	await wait_process_frames(2)
	assert_eq(Missions.progress(&"caged_spirits"), 2)
	for i in 5:
		var open := i in [1, 3]
		assert_eq(_cage(i).is_open, open, "cage %d" % i)
		assert_eq(_cage(i).is_interactable(), not open, "cage %d" % i)
		assert_eq(is_instance_valid(_cage(i).spirit), not open, "spirit %d" % i)
		assert_almost_eq((_cage(i).get_node(^"Model/prison_cage_door") as Node3D).rotation_degrees.y, -90.0 if open else 0.0, 0.01)
	for i in [0, 2, 4]:
		await _free_spirit(i)
	assert_true(Missions.is_done(&"caged_spirits"), "the rest finish it")


func test_a_save_without_cages_loads_them_shut() -> void:
	Missions.load_state({"active": ["warden"], "done": ["the_seal"]})
	_cages.load_state({})
	for i in 5:
		assert_false(_cage(i).is_open)
		assert_true(is_instance_valid(_cage(i).spirit))


func test_an_old_save_past_gozu_can_still_free_them() -> void:
	Missions.load_state({"active": ["the_summit"], "done": ["warden"], "steps": {"the_summit": 1}})
	_cages.load_state({})
	assert_true(&"caged_spirits" in Missions.active())
	assert_true(_cage(0).is_interactable())
	for i in 5:
		Missions.talked_to(&"caged_spirit")
	assert_true(Missions.is_done(&"caged_spirits"))
	assert_eq(Missions.step_number(&"the_summit"), 1, "the summit keeps its place")


func test_waypoint_picks_the_nearest_shut_cage() -> void:
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	_player.global_position = Vector3(21, 0, 3)
	Missions.load_state(FREEING)
	await wait_process_frames(2)
	assert_eq(waypoint.target(), _cage(2))
	await _free_spirit(2)
	await wait_process_frames(2)
	assert_eq(waypoint.target(), _cage(3), "moves on once it is open")


func test_map_cages_each_hold_their_own_spirit() -> void:
	var map := MAP.instantiate()
	var spirits: Array[Node] = []
	for cage in map.get_node(^"Cave/Cages").get_children():
		if &"spirit" in cage:
			var spirit := cage.spirit as Node3D
			assert_not_null(spirit, cage.name)
			assert_false(spirit in spirits, "%s shares a spirit" % cage.name)
			spirits.append(spirit)
			var inside: Vector3 = cage.transform.affine_inverse() * (spirit.position + Vector3.UP * 1.2)
			var room := AABB(Vector3(-0.6, -3.7, -0.6), Vector3(1.2, 1.6, 1.2)) if "hook" in cage else AABB(Vector3(-1.5, 0, -1), Vector3(3, 2.2, 2))
			assert_true(room.has_point(inside), "%s holds its spirit" % cage.name)
	assert_eq(spirits.size(), 9, "five for the seal, four for the last night")
	map.free()


func test_the_count_goes_up_once_and_the_cage_ends_empty() -> void:
	Missions.load_state(FREEING)
	_player.position = Vector3(0, 0, 1.8)
	Engine.time_scale = 5.0
	_cage(0).start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _release(0) == null, 5.0), "the effects clean up")
	Engine.time_scale = 1.0
	assert_eq(Missions.progress(&"caged_spirits"), 1)
	assert_false(is_instance_valid(_cage(0).spirit))
	for part: MeshInstance3D in _cage(0).get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		assert_null(part.material_overlay, "no fire left on %s" % part.name)


func test_two_cages_freed_at_once_both_count() -> void:
	Missions.load_state(FREEING)
	Engine.time_scale = 5.0
	_cage(0).start_dialogue(_player)
	await wait_process_frames(3)
	_cage(1).start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cage(0).is_open and _cage(1).is_open, 5.0))
	assert_eq(Missions.progress(&"caged_spirits"), 2)


func test_only_the_last_release_is_the_big_one() -> void:
	Missions.load_state(FREEING)
	for i in 4:
		_cage(i).start_dialogue(_player)
		assert_false(_release(i).last, "cage %d" % i)
	_cage(4).start_dialogue(_player)
	assert_true(_release(4).last)


func test_leaving_the_game_at_any_moment_of_a_release() -> void:
	for wait: float in [0.1, 0.5, 0.9, 1.6, 3.0, 3.6, 7.0]:
		_build()
		Missions.load_state(FREEING)
		_cage(0).start_dialogue(_player)
		Engine.time_scale = 5.0
		await get_tree().create_timer(wait).timeout
		Engine.time_scale = 1.0
		_root.free()
		await wait_process_frames(2)
	assert_eq(Missions.progress(&"caged_spirits"), 1, "only the longest wait got to the count")


func test_the_spirit_keeps_clear_of_the_player_and_the_cage() -> void:
	for scene: PackedScene in [CAGE, TOP_CAGE]:
		for spot: Vector3 in [Vector3(0, 0, 1.75), Vector3(1.1, 0, 1.7), Vector3(-1.1, 0, 1.7), Vector3(-2.2, 0, 0.2), Vector3(2.2, 0, -0.3), Vector3(0.5, 0, 4.0)]:
			_build(scene)
			_player.position = spot
			Missions.load_state(FREEING)
			_cage(0).start_dialogue(_player)
			var release := _release(0)
			release._set_out()
			var nearest := INF
			var time := 0.0
			var bars := AABB(Vector3(-1.55, 0, -1.05), Vector3(3.1, 2.3, 2.1))
			var through := 0
			while time < Release.FLIGHT_SECONDS:
				var at: Vector3 = release._spot_at(time)
				var standing := _player.position + Vector3.UP * clampf(at.y, 0.3, 1.6)
				nearest = minf(nearest, at.distance_to(standing))
				if time > Release.LEAVE_SECONDS and bars.has_point(at):
					through += 1
				time += 0.02
			assert_gt(nearest, 0.4, "%s from %s" % [_cage(0).get_node(^"Model").scene_file_path.get_file(), spot])
			assert_eq(through, 0, "back through the bars from %s" % spot)


func test_the_top_cage_throws_its_lids_up() -> void:
	_build(TOP_CAGE)
	Missions.load_state(FREEING)
	await _free_spirit(0)
	assert_almost_eq(_door_turn(0, ^"Model/prison_cage_top_lid_l").z, 112.0, 0.01)
	assert_almost_eq(_door_turn(0, ^"Model/prison_cage_top_lid_r").z, -112.0, 0.01)
	assert_false(_cage(0).lock.visible)
	assert_eq(Missions.progress(&"caged_spirits"), 1)
	_cage(1).open_now()
	assert_almost_eq(_door_turn(1, ^"Model/prison_cage_top_lid_l").z, 112.0, 0.01)
	assert_false(_cage(1).lock.visible)
	assert_null(_release(1), "a loaded cage plays nothing")


func _fits(i: int, at: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 0.976
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = _cage(i).to_global(at + Vector3.UP * 0.5)
	query.collision_mask = 1
	query.exclude = [_player.get_rid(), (_cage(i).spirit as CollisionObject3D).get_rid()] if is_instance_valid(_cage(i).spirit) else [_player.get_rid()]
	return get_viewport().world_3d.direct_space_state.intersect_shape(query, 1).is_empty()


func _top_at(i: int, x: float, z: float) -> float:
	var from := _cage(i).to_global(Vector3(x, 5.0, z))
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.5, 1, [_player.get_rid()])
	return (get_viewport().world_3d.direct_space_state.intersect_ray(query)["position"] as Vector3).y


func test_only_an_open_cage_lets_him_through_its_door() -> void:
	_cage(1).open_now()
	await wait_physics_frames(3)
	for z: float in [1.2, 0.92, 0.6]:
		assert_false(_fits(0, Vector3(0.0, 0.26, z)), "shut at %.2f" % z)
		assert_true(_fits(1, Vector3(-0.1, 0.26, z)), "open at %.2f" % z)
	for spot: Vector3 in [Vector3(-0.9, 0.26, -0.4), Vector3(0.95, 0.26, -0.5), Vector3(0.95, 0.26, 0.4)]:
		assert_true(_fits(1, spot), "room inside at %s" % spot)
	for i in 2:
		assert_false(_fits(i, Vector3(-1.4, 0.26, 0.0)), "side bars")
		assert_false(_fits(i, Vector3(0.0, 0.26, -0.9)), "back bars")
		assert_almost_eq(_top_at(i, 0.0, 0.0), 2.12, 0.02, "a roof to stand on")
	assert_true(_cage(1).is_in_group(&"camera_ignore"))
	assert_false(_cage(0).is_in_group(&"camera_ignore"))


func test_the_top_cage_has_a_way_out_for_who_falls_in() -> void:
	_build(TOP_CAGE)
	_cage(1).open_now()
	await wait_physics_frames(3)
	assert_almost_eq(_top_at(0, 0.3, 0.2), 2.155, 0.02, "lids hold him")
	var ground := _top_at(1, 0.3, 0.2)
	var step := _top_at(1, -0.7, -0.5)
	var rim := _top_at(1, 0.0, -0.92)
	assert_almost_eq(ground, 0.2, 0.02)
	assert_almost_eq(rim, 2.05, 0.02, "bars end where they are seen")
	assert_between(step - ground, 0.3, 1.07, "a jump up the barrel")
	assert_between(rim - step, 0.3, 1.07, "a jump over the rim")


func _load_inside(open: Array) -> void:
	Missions.load_state(FREEING)
	var inside := _cage(1).to_global(Vector3(-0.5, 0.25, -0.1))
	_player.load_state(JSON.parse_string(JSON.stringify({"position": [inside.x, inside.y, inside.z], "health": 100.0})))
	_cages.load_state({"open": open})
	_player.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_physics_frames(20)
	assert_lt(_player.global_position.distance_to(inside), 0.4, "still where he saved")


func _walk_to(goal: Vector3, frames: int) -> void:
	for i in frames:
		var way := goal - _player.global_position
		_player.spring_arm_pivot.rotation.y = atan2(-way.x, -way.z)
		Input.action_press(&"forward")
		await wait_physics_frames(1)
	Input.action_release(&"forward")


func test_a_save_made_inside_an_open_cage_lets_him_walk_out() -> void:
	await _load_inside(["Cage1"])
	await _walk_to(_cage(1).to_global(Vector3(-0.1, 0.25, 0.3)), 40)
	await _walk_to(_cage(1).to_global(Vector3(-0.1, 0.0, 3.0)), 90)
	assert_gt(_cage(1).to_local(_player.global_position).z, 1.5, "outside")


func test_a_save_made_inside_while_it_opened_does_not_lock_him_in() -> void:
	await _load_inside([])
	assert_true(_cage(1).is_interactable())
	_cage(1).start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _cage(1).is_open, 15.0), "he can still open it")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _player.is_talking, 5.0), "and is free")
	await _walk_to(_cage(1).to_global(Vector3(-0.1, 0.25, 0.3)), 40)
	await _walk_to(_cage(1).to_global(Vector3(-0.1, 0.0, 3.0)), 90)
	assert_gt(_cage(1).to_local(_player.global_position).z, 1.5, "outside")
