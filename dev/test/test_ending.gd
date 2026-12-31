extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const ENDING := preload("res://ui/ending/ending.tscn")
const STAGE := preload("res://ui/ending/ending_stage.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const KAZUO := preload("res://characters/npcs/kazuo.tscn")
const HISAKO := preload("res://characters/npcs/hisako.tscn")
const DAY_NIGHT := preload("res://levels/map/day_night.tscn")
const HAT := &"rice_hat"
const KAZUO_AT := Vector3(0, 0.05, 0)

var _root: Node3D
var _player: Player
var _kazuo: NPC
var _hisako: NPC
var _hud: CanvasLayer
var _ending: Node
var _missions: Dictionary
var _inventory: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)


func before_each() -> void:
	Inventory.load_state({})
	Missions.load_state({"active": ["the_truth"], "done": ["jigoku_no_shima"]})
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 1.5)
	_root.add_child(_player)
	_kazuo = KAZUO.instantiate()
	_kazuo.position = KAZUO_AT
	_root.add_child(_kazuo)
	_hisako = HISAKO.instantiate()
	_hisako.position = Vector3(1.2, 0.05, 0)
	_root.add_child(_hisako)
	_hud = CanvasLayer.new()
	_root.add_child(_hud)
	_ending = ENDING.instantiate()
	_root.add_child(_ending)
	await wait_physics_frames(3)


func after_each() -> void:
	Engine.time_scale = 1.0
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	Dialogue.show()
	for action: StringName in [&"ui_cancel", &"ui_accept"]:
		Input.action_release(action)
	if is_instance_valid(_root):
		_root.free()
	get_tree().paused = false
	Missions.load_state({"active": []})


func _add_box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_root.add_child(body)


func _finish_truth() -> void:
	Missions.talked_to(&"kazuo")


func _stage() -> Node3D:
	return _ending._stage


func test_scene_starts_at_once_and_holds_the_popups() -> void:
	_finish_truth()
	assert_not_null(_stage(), "scene starts")
	assert_true(get_tree().paused, "nothing can hurt the player")
	assert_true(get_viewport().get_camera_3d() == _stage()._camera, "own camera")
	assert_false(_hud.visible, "HUD hidden")
	assert_false(_ending._screen.visible, "no title yet")
	for i in 5:
		await get_tree().process_frame
	assert_false(Dialogue.active, "popups wait")
	assert_true(Missions.has_popups())


func test_reward_and_mission_are_already_saved_state_when_it_starts() -> void:
	_finish_truth()
	assert_true("the_truth" in Missions.save_state()["done"])
	assert_eq(Inventory.count(&"halo"), 1)
	assert_almost_eq(_player.save_state()["position"][2], _player.global_position.z, 0.001)


func test_quitting_half_way_keeps_one_halo_after_loading(time: float = use_parameters([0.0, STAGE.SETTLE_AT - 0.1, STAGE.SETTLE_AT + 0.1, STAGE.TITLE_AT])) -> void:
	_finish_truth()
	_stage().show_at(time)
	var missions := Missions.save_state()
	var bag := Inventory.save_state()
	var body := _player.save_state()
	_ending.free()
	get_tree().paused = false
	Inventory.load_state(JSON.parse_string(JSON.stringify(bag)))
	Missions.load_state(JSON.parse_string(JSON.stringify(missions)))
	_player.load_state(JSON.parse_string(JSON.stringify(body)))
	_ending = ENDING.instantiate()
	_root.add_child(_ending)
	await wait_process_frames(3)
	_finish_truth()
	assert_null(_stage(), "no replay")
	assert_true(Missions.is_done(&"the_truth"))
	assert_eq(Inventory.count(&"halo"), 1, "one Halo, never lost or doubled")
	assert_eq(_player.equipment.get_equipped(&"head") != null, time > STAGE.SETTLE_AT)


func test_dying_before_the_talk_still_gives_one_halo() -> void:
	_player.stats.take_damage(9999.0)
	assert_false(_player.is_alive())
	_finish_truth()
	assert_null(_stage(), "no scene over a dead player")
	assert_eq(Inventory.count(&"halo"), 1)
	_player.respawn()
	_finish_truth()
	assert_eq(Inventory.count(&"halo"), 1)


func test_day_and_night_carry_on_after_it() -> void:
	var sky := DAY_NIGHT.instantiate()
	sky.name = "DayNight"
	_root.add_child(sky)
	sky.phase = 2
	sky.set_night()
	var night: Environment = sky.environment
	_finish_truth()
	_stage().show_at(STAGE.CRANE_AT)
	assert_true(sky.get_node(^"WorldEnvironment").environment != night, "scene lights a copy")
	_stage().show_at(STAGE.TITLE_AT)
	_stage().finish()
	assert_true(sky.get_node(^"WorldEnvironment").environment == night, "own sky is back")
	assert_eq(sky.phase, 0)
	assert_almost_eq(night.background_energy_multiplier, 1.0, 0.001)
	assert_almost_eq(sky.sun_light.light_energy, 1.0, 0.001)
	assert_true(sky.sky_anchor.visible)
	assert_false(sky.timer.is_stopped(), "clock runs")
	assert_almost_eq(sky.timer.time_left, sky.timer.wait_time, 0.5)
	sky.timer.timeout.emit()
	assert_eq(sky.phase, 1, "sunset comes next")
	assert_gt(_height(sky, &"sun_way"), 0.0, "sun still up")
	sky.timer.timeout.emit()
	assert_eq(sky.phase, 2, "then night")
	assert_lt(_height(sky, &"sun_way"), 0.0)
	assert_gt(_height(sky, &"moon_way"), 0.0)


func _height(sky: Node3D, part: StringName) -> float:
	var look := (sky.environment as Environment).sky.sky_material as ShaderMaterial
	return look.get_shader_parameter(part).y


func test_halo_lands_on_the_head_and_the_old_hat_stays_in_the_bag() -> void:
	assert_true(Inventory.add(HAT, 1))
	_player.equip(HAT)
	_finish_truth()
	_stage().show_at(STAGE.SETTLE_AT - 0.1)
	assert_eq(_player.equipment.get_equipped(&"head").id, HAT, "not yet")
	assert_true(_stage()._halo.visible)
	_stage().show_at(STAGE.SETTLE_AT + 0.1)
	assert_eq(_player.equipment.get_equipped(&"head").id, &"halo", "worn")
	assert_false(_stage()._halo.visible, "only one halo shows")
	assert_eq(Inventory.count(HAT), 1, "old hat kept")
	assert_eq(Inventory.count(&"halo"), 1)
	assert_eq(Inventory.gear(&"head"), &"halo", "in its place on the hero")
	_stage().show_at(STAGE.SETTLE_AT + 0.2)
	assert_eq(_player.equipment.get_equipped(&"head").id, &"halo", "never toggled off")


func test_a_halo_already_worn_stays_on() -> void:
	assert_true(Inventory.add(&"halo", 1))
	_player.equip(&"halo")
	_finish_truth()
	_stage().show_at(STAGE.SETTLE_AT + 0.1)
	assert_eq(_player.equipment.get_equipped(&"head").id, &"halo")
	assert_eq(Inventory.count(&"halo"), 1)


func test_it_ends_with_the_halo_and_play_goes_on_where_he_stood() -> void:
	_finish_truth()
	var spot := _player.global_position
	var turned := _hisako.rotation.y
	_ending._clock = STAGE.CRANE_AT - 0.1
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _stage() == null and not _ending._leaving, 4.0), "play goes on")
	assert_false(_ending._screen.visible, "no title before the lanterns")
	assert_false(get_tree().paused and not Dialogue.active)
	assert_eq(_player.equipment.get_equipped(&"head").id, &"halo")
	assert_true(_player.camera.current, "player's camera is back")
	assert_true(_hud.visible, "HUD is back")
	assert_true(Dialogue.visible)
	assert_almost_eq(_player.global_position.distance_to(spot), 0.0, 0.05)
	assert_almost_eq(_hisako.rotation.y, turned, 0.2, "villagers turn back")
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 2.0), "then the popups")
	assert_eq(Fixtures.popup_kind(), "Mission Complete")
	assert_true(&"lantern_night" in Missions.active())


func test_leaving_in_the_middle_brings_the_popups_back() -> void:
	_finish_truth()
	assert_false(Dialogue.visible, "hidden during the scene")
	_root.free()
	assert_true(Dialogue.visible, "back after leaving")


func test_holding_a_button_skips_it() -> void:
	_finish_truth()
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_press(&"ui_cancel")
	Engine.time_scale = 4.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _ending._held > 0.0, 1.0), "counts the hold")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _stage() == null and not _ending._leaving, 3.0), "skips")
	assert_eq(_player.equipment.get_equipped(&"head").id, &"halo", "skipping still gives him the halo")


func test_the_press_that_ended_the_talk_never_skips() -> void:
	Input.action_press(&"ui_accept")
	_finish_truth()
	Engine.time_scale = 4.0
	for i in 60:
		await get_tree().process_frame
	assert_eq(_ending._held, 0.0)
	assert_false(_ending._screen.visible)


func test_a_finished_save_never_replays_it() -> void:
	_ending.free()
	Missions.load_state({"active": [], "done": ["jigoku_no_shima", "the_truth"]})
	_ending = ENDING.instantiate()
	_root.add_child(_ending)
	await wait_process_frames(3)
	Missions.changed.emit()
	assert_null(_stage())


func test_without_kazuo_play_just_goes_on() -> void:
	_kazuo.free()
	_finish_truth()
	assert_null(_stage())
	assert_false(get_tree().paused)
	assert_eq(Inventory.count(&"halo"), 1)


func test_camera_stays_upright_and_sees_him_from_every_side() -> void:
	_add_box(Vector3(6, 5, 0.4), Vector3(0, 2.5, -1.6))
	_add_box(Vector3(0.4, 5, 3), Vector3(-2.6, 2.5, 1.0))
	await wait_physics_frames(2)
	for turn in 8:
		var stage: Node3D = STAGE.new()
		_player.global_position = KAZUO_AT + Vector3(0, 0, 1.3).rotated(Vector3.UP, TAU * turn / 8.0)
		if turn == 4:
			_player.global_position.z = -1.1
		_root.add_child(stage)
		stage.begin(_player, _kazuo)
		var space := _root.get_world_3d().direct_space_state
		for step in 60:
			var time := step * 0.5
			stage.show_at(time)
			var eye: Transform3D = stage._camera.global_transform
			assert_almost_eq(eye.basis.x.y, 0.0, 0.001, "no tilt, side %d at %.1f" % [turn, time])
			assert_gt(eye.basis.y.y, 0.3, "never flips, side %d at %.1f" % [turn, time])
			if time < STAGE.CRANE_AT + 3.0:
				var ray := PhysicsRayQueryParameters3D.create(_player.global_position + Vector3.UP * 0.8, eye.origin, 0xFFFFFFFF, [_player.get_rid()])
				assert_true(space.intersect_ray(ray).is_empty(), "player in view, side %d at %.1f" % [turn, time])
		stage.finish()
		stage.free()


func test_the_map_still_has_what_the_scene_looks_for() -> void:
	var state := (load("res://levels/map/map.tscn") as PackedScene).get_state()
	var found: Array[String] = []
	for i in state.get_node_count():
		found.append(String(state.get_node_path(i)))
	for path in ["./Player", "./DayNight", "./Terrain3D", "./Sea/Near", "./Village/NPCs/Kazuo"]:
		assert_has(found, path)
