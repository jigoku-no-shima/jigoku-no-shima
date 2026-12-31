extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const OldSave := preload("res://dev/test/test_old_save.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const FARMER := preload("res://characters/npcs/farmer.tscn")
const MAP := preload("res://levels/map/map.tscn")
const QUEST := &"foul_water"
const MALLET := &"wooden_mallet"
const SLOT := 2
const BEFORE: Array[String] = ["where_am_i", "seek_the_elder", "lost_kairi", "field_work"]

var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_dialogue()
	if _in_game():
		get_tree().unload_current_scene()
		await wait_process_frames(1)
	Save.delete_slot(SLOT)
	Missions.load_state({"active": []})
	Inventory.load_state({})


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == Save.GAME_SCENE


func _done(more: Array) -> Array:
	return BEFORE + more


func _at_step(step: int) -> Dictionary:
	return {"active": ["foul_water"], "done": _done(["shore_pests"]), "steps": {"foul_water": step}}


func _open_save(missions: Dictionary) -> Node:
	var data: Dictionary = JSON.parse_string(OldSave.OLD_SAVE)
	data["systems"]["missions"] = missions
	Save.delete_slot(SLOT)
	DirAccess.make_dir_recursive_absolute(Save.SAVE_DIR)
	var file := FileAccess.open(Save.slot_path(SLOT), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	assert_true(Save.start_slot(SLOT))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _in_game() and not Save.is_loading(), 60), "game scene opened")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.2)
	return get_tree().current_scene


func test_saves_past_the_quest_count_it_as_done(state: Dictionary = use_parameters([
	{"active": ["sticky_situation"], "done": BEFORE + ["shore_pests"], "steps": {"sticky_situation": 0}},
	{"active": ["sticky_situation"], "done": BEFORE + ["shore_pests"], "steps": {"sticky_situation": 1}},
	{"active": ["broken_twig"], "done": BEFORE + ["shore_pests", "sticky_situation"]},
	{"active": ["the_seal"], "done": BEFORE + ["sticky_situation", "broken_twig", "splinter", "find_joen"]},
	{"active": [], "done": BEFORE + ["sticky_situation", "broken_twig", "splinter", "find_joen", "the_seal", "warden", "the_summit", "jigoku_no_shima", "the_truth"]},
])) -> void:
	Missions.load_state(state)
	assert_true(Missions.is_done(QUEST))
	assert_false(QUEST in Missions.active())
	for popup in Missions._popups:
		assert_ne(popup.get("heading", ""), "Foul Water", "no popup")
	var again := Missions.save_state()
	Missions.load_state(again)
	assert_eq(Missions.done().count(QUEST), 1, "once after saving and loading again")
	if &"sticky_situation" in Missions.done():
		assert_lt(Missions.done().find(QUEST), Missions.done().find(&"sticky_situation"))
	if &"shore_pests" in Missions.active():
		for i in 5:
			Missions.defeated(&"akaname")
		Missions.talked_to(&"farmer")
		assert_true(Missions.is_done(&"shore_pests"))
		assert_false(QUEST in Missions.active(), "a late Pests on the Shore never starts it")


func test_saves_before_the_quest_do_not_skip_it(state: Dictionary = use_parameters([
	{"active": ["field_work"], "done": ["where_am_i", "seek_the_elder", "lost_kairi"]},
	{"active": ["shore_pests"], "done": BEFORE, "counts": {"shore_pests": 3}},
	{"active": ["shore_pests"], "done": BEFORE, "steps": {"shore_pests": 1}},
	{"active": [], "done": BEFORE + ["shore_pests"]},
])) -> void:
	Missions.load_state(state)
	assert_false(Missions.is_done(QUEST))
	assert_false(QUEST in Missions.active())


func test_steps_of_the_neighbours_are_unchanged() -> void:
	assert_eq(Missions.get_mission(&"shore_pests").steps.size(), 2)
	assert_eq(Missions.get_mission(&"sticky_situation").steps.size(), 2)
	assert_eq(Missions.get_mission(&"shore_pests").next_mission, &"")


func test_an_old_save_in_sticky_situation_opens_on_green_fields() -> void:
	var game := await _open_save({"active": ["sticky_situation"], "done": _done(["shore_pests"]), "steps": {"sticky_situation": 1}})
	assert_true(game.get_node(^"Map/RiceFields").get(&"flooded"))
	assert_null(game.get_node_or_null(^"Map/Bathhouse/GiantAkaname"), "nobody nests there")
	assert_null(game.get_node_or_null(^"Map/Bathhouse/Arena/Barrier"))
	assert_true(game.has_node(^"Map/Forest/CedarSpirit"))
	assert_eq(Missions.active(), [&"sticky_situation"] as Array[StringName])
	assert_false(Missions.has_popups())
	assert_false(Dialogue.active)
	var farmer: NPC = game.get_node(^"Map/Village/NPCs/Farmer")
	assert_false(farmer.can_offer_mission())


func test_an_old_save_in_pests_on_the_shore_still_gets_the_quest() -> void:
	var game := await _open_save({"active": ["shore_pests"], "done": _done([]), "steps": {"shore_pests": 1}})
	assert_false(game.get_node(^"Map/RiceFields").get(&"flooded"))
	var giant: AkanameGiant = game.get_node(^"Map/Bathhouse/GiantAkaname")
	assert_false(giant.is_awake(), "only an old tub so far")
	assert_false(giant.can_be_locked_on())
	assert_eq(giant.anim_player.current_animation, "entrance")
	assert_almost_eq(giant.anim_player.current_animation_position, 0.0, 0.001)
	assert_false(game.get_node(^"Map/Bathhouse/Mallet").visible)
	var farmer: NPC = game.get_node(^"Map/Village/NPCs/Farmer")
	assert_true(farmer.can_offer_mission())
	assert_false(farmer._offer_locked(), "offered in the talk that ends the pests")


func test_saves_at_the_gate_and_after_it() -> void:
	var game := await _open_save(_at_step(4))
	assert_true(game.get_node(^"Map/RiceFields").get(&"flooded"), "broken gate stays broken")
	assert_eq(Missions.step_number(QUEST), 4)


func _map() -> Node3D:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	return map


func _take(spot: Node, player: Player) -> void:
	spot.start_dialogue(player)
	assert_true(player.is_talking, "busy lifting it")
	assert_false(spot.is_interactable())
	assert_eq(Inventory.count(MALLET), 0, "not before it is up")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Missions.has_popups() or Dialogue.active, 12.0), "told what he got")
	Missions._popups.clear()
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	get_tree().paused = false
	assert_false(player.is_talking, "free again")


func test_the_mallet_can_always_be_taken_again() -> void:
	var map := await _map()
	var spot := map.get_node(^"Bathhouse/Mallet")
	var gate := map.get_node(^"Bathhouse/Spring/GateSpot")
	var player: Player = map.get_node(^"Player")
	assert_false(spot.is_interactable())
	Missions.load_state(_at_step(1))
	assert_true(spot.visible)
	assert_false(spot.is_interactable(), "the giant comes first")
	Missions.load_state(_at_step(2))
	Missions._popups.clear()
	player.global_position = spot.global_position + Vector3(0.2, -0.6, 1.2)
	await _take(spot, player)
	assert_eq(Inventory.count(MALLET), 1)
	assert_true(player.equipment.is_equipped(Items.get_item(MALLET) as EquipmentData), "in his hands")
	assert_eq(Missions.step_number(QUEST), 3)
	assert_false(spot.visible)
	Inventory.remove(MALLET, 1)
	assert_true(spot.is_interactable(), "lost, so it lies there again")
	await wait_process_frames(2)
	assert_true(spot.get_node(^"Model").transform.is_equal_approx(spot._rest), "where it stood")
	assert_true(gate.is_interactable())
	gate.start_dialogue(player)
	assert_string_contains(Dialogue.text_label.text, "mallet in the changing room")
	assert_eq(Missions.step_number(QUEST), 3)
	Dialogue.hide_dialogue()
	player.unequip()
	await _take(spot, player)
	assert_eq(Inventory.count(MALLET), 1)
	Missions._popups.clear()


func test_a_mallet_owned_before_is_enough() -> void:
	Inventory.add(MALLET, 1)
	Missions.load_state(_at_step(1))
	Missions.defeated(&"akaname_giant")
	assert_eq(Missions.step_number(QUEST), 3)


func test_a_full_bag_keeps_the_mallet_waiting() -> void:
	var map := await _map()
	Missions.load_state(_at_step(2))
	for i in Inventory.capacity():
		Inventory.add(&"sword", 1)
	var spot := map.get_node(^"Bathhouse/Mallet")
	spot.start_dialogue(null)
	assert_eq(Inventory.count(MALLET), 0)
	assert_eq(Missions._popups.size(), 1)
	assert_true(spot.is_interactable())
	Missions._popups.clear()
	Inventory.remove(&"sword", 1)
	await _take(spot, map.get_node(^"Player"))
	assert_eq(Inventory.count(MALLET), 1)


func test_a_taken_mallet_does_not_come_back_after_the_quest() -> void:
	var map := await _map()
	var spot := map.get_node(^"Bathhouse/Mallet")
	Missions.load_state({"active": ["sticky_situation"], "done": _done(["shore_pests", "foul_water"])})
	assert_true(spot.is_interactable(), "a save that skipped the quest can still find it")
	await _take(spot, map.get_node(^"Player"))
	Inventory.remove(MALLET, 1)
	assert_false(spot.is_interactable())
	assert_eq(spot.save_state(), {"taken": true})


func test_breaking_the_gate_lets_the_water_run() -> void:
	var map := await _map()
	var gate := map.get_node(^"Bathhouse/Spring/GateSpot")
	var fields := map.get_node(^"RiceFields")
	var player: Player = map.get_node(^"Player")
	Missions.load_state(_at_step(3))
	Inventory.add(MALLET, 1)
	Missions._popups.clear()
	player.global_position = gate.global_position + Vector3(2.5, 0.5, 0)
	gate.start_dialogue(player)
	assert_true(player.equipment.is_equipped(Items.get_item(MALLET) as EquipmentData))
	assert_eq(Inventory.equipped_slot(MALLET), 0)
	assert_true(player.is_talking, "busy swinging")
	assert_false(gate.is_interactable())
	assert_eq(Missions.step_number(QUEST), 3, "not before the blow")
	assert_true(await wait_until(func() -> bool: return Missions.step_number(QUEST) == 4, 14.0))
	assert_almost_eq(gate.fields.front_point(), gate.fields.water_gate.global_position, Vector3.ONE * 1.5, "foam starts at the gate")
	assert_true(map.get_node(^"Bathhouse/Spring/WaterGate").get(&"open"))
	assert_false(fields.get(&"flooded"), "the water still has a way to go")
	assert_true(await wait_until(func() -> bool: return fields.get(&"flooded"), 4.0))
	assert_true(await wait_until(func() -> bool: return not player.is_talking, 2.0))
	assert_true(gate._foam.is_empty())
	await wait_physics_frames(2)
	assert_eq(fields.process_mode, Node.PROCESS_MODE_INHERIT)


func test_filling_ends_with_the_fields_as_built() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var paddy := map.get_node(^"RiceFields/Paddies/Paddy1")
	fields.release()
	fields.fill()
	await wait_seconds(0.4)
	assert_false(fields.flooded, "no switch before the water is there")
	for part: NodePath in [^"Water", ^"Mud", ^"GreenRice", ^"DryRice"]:
		assert_true((paddy.get_node(part) as Node3D).visible, "%s is there while the water spreads" % part)
	assert_lt(float((paddy.get_node(^"Water") as GeometryInstance3D).get_instance_shader_parameter(&"spread")), 8.0)
	assert_true(await wait_until(func() -> bool: return fields.flooded, fields.fill_seconds() + 1.0))
	assert_false((paddy.get_node(^"Mud") as Node3D).visible)
	assert_false((paddy.get_node(^"DryRice") as Node3D).visible)
	assert_gt(float((paddy.get_node(^"Water") as GeometryInstance3D).get_instance_shader_parameter(&"spread")), 5000.0)
	await wait_physics_frames(2)
	assert_eq(fields.process_mode, Node.PROCESS_MODE_INHERIT)


func test_the_gate_scene_plays_and_can_be_skipped(after: float = use_parameters([-1.0, 0.1, 1.2, 3.5, 6.0, 9.0, 13.0, 17.0])) -> void:
	var game := await _open_save(_at_step(3))
	var gate := game.get_node(^"Map/Bathhouse/Spring/GateSpot")
	var fields := game.get_node(^"Map/RiceFields")
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	Missions._popups.clear()
	Inventory.add(MALLET, 1)
	player.global_position = gate.fields.water_gate.to_global(Vector3(0.3, 0.4, 1.7))
	await wait_physics_frames(20)
	gate.start_dialogue(player)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 9.0), "the scene starts")
	var stood := player.global_position
	var rests := {}
	for path: NodePath in [^"Broken/Log", ^"Broken/Plank2", ^"Broken/Plank", ^"WedgeRest"]:
		var piece := gate.fields.water_gate.get_node(path) as Node3D
		rests[piece] = gate._rests.get(piece, piece.transform)
	var levels := {}
	for water: Node3D in fields.find_children("Water", "CSGPolygon3D", true, false):
		levels[water] = water.position.y
	if after >= 0.0:
		await Fixtures.wait_for(get_tree(), func() -> bool: return false, after)
		Input.action_press(&"ui_cancel")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 45.0 if after < 0.0 else 3.5), "and ends")
	Input.action_release(&"ui_cancel")
	assert_eq(Missions.step_number(QUEST), 4)
	assert_true(fields.flooded)
	assert_true(gate.fields.water_gate.open)
	assert_false(get_tree().paused)
	assert_false(player.is_talking)
	assert_true(player.camera.current)
	assert_eq(player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq((fields.get_node(^"Animals/Crows1") as Node).process_mode, Node.PROCESS_MODE_INHERIT)
	assert_false((cutscene.get_node(^"Bars/Old") as CanvasItem).visible)
	assert_almost_eq(player.global_position, stood, Vector3.ONE * 0.2, "the water never moves him")
	for water: Node3D in levels:
		assert_almost_eq(water.position.y, float(levels[water]), 0.001, "%s is at its level" % water.get_parent().name)
	for piece: Node3D in rests:
		assert_true(piece.is_visible_in_tree(), "%s stays" % piece.name)
		assert_true(piece.transform.is_equal_approx(rests[piece]), "%s lies where it is solid" % piece.name)
	assert_eq((game.get_node(^"Map/Stream/PlankBridge2/Model") as Node3D).position, Vector3.ZERO)
	assert_gt(float((fields.get_node(^"Paddies/Paddy10/Water") as GeometryInstance3D).get_instance_shader_parameter(&"spread")), 5000.0)


func test_every_field_waits_for_the_one_above() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var plan: Dictionary = fields._plan_fill()
	assert_eq(plan.size(), 10)
	for step: Array in fields.FLOW:
		if step[1] != "":
			assert_gt(float(plan[step[0]]["start"]), float(plan[step[1]]["start"]) + 0.8, "%s after %s" % [step[0], step[1]])
			var mouth: Vector2 = plan[step[0]]["from"]
			var water := fields.get_node("Paddies/%s/Water" % step[0]) as CSGPolygon3D
			assert_true(Geometry2D.is_point_in_polygon(Vector2(mouth.x - water.global_position.x, water.global_position.z - mouth.y), water.polygon), "%s is filled from inside" % step[0])


func test_the_gate_scene_is_short_and_the_water_never_gone_for_long() -> void:
	var map := await _map()
	var gate := map.get_node(^"Bathhouse/Spring/GateSpot")
	var fields := map.get_node(^"RiceFields")
	gate._list_marks()
	gate._plan_run()
	var seconds: float = gate.BEND_SECONDS + gate.STILL_SECONDS + gate._run_seconds() + fields.fill_seconds() + gate.REST_SECONDS + gate.CROSS_SECONDS
	assert_between(seconds, 18.0, 20.0, "from the second blow to the end")
	var hidden := 0
	for reach: float in gate._times:
		if fields.is_underground(reach):
			hidden += 1
	assert_lt(hidden / 60.0, 1.2, "under the village")


func test_banks_hold_the_stream() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var data: Object = map.get_node(^"Terrain3D").get(&"data")
	for course: Path3D in fields.courses:
		var water := course.get_node(^"Water") as GeometryInstance3D
		var covers: Vector4 = water.get_instance_shader_parameter(&"covers")
		var run := 7.0
		while run < course.curve.get_baked_length() - 6.0:
			var at := course.to_global(course.curve.sample_baked(run))
			var way := course.to_global(course.curve.sample_baked(run + 0.5)) - at
			var across := Vector3(-way.z, 0.0, way.x).normalized()
			for side: float in [-2.0, 2.0]:
				assert_gt(float(data.call(&"get_surface_height", at + across * side)), at.y, "%s bank at %.0f" % [course.name, run])
			if run < covers.z or run > covers.w:
				assert_lt(float(data.call(&"get_surface_height", at)), at.y - 0.1, "%s bed at %.0f" % [course.name, run])
			run += 1.0


func test_the_last_talk_leads_to_cedar() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var farmer: NPC = FARMER.instantiate()
	add_child_autofree(farmer)
	await wait_process_frames(2)
	Missions.load_state(_at_step(4))
	farmer.start_dialogue(player)
	farmer.begin_talking()
	var pages: Array[String] = []
	while Dialogue.active:
		pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	assert_eq(pages.size(), 2)
	assert_string_contains(pages[1], "Give him this tree sap and ask him to please leave. [Okay]")
	assert_true(Missions.is_done(QUEST))
	assert_eq(Missions.active(), [&"sticky_situation"] as Array[StringName])
	assert_eq(Inventory.count(&"tree_sap"), 1)
	Missions._popups.clear()


func test_he_walks_to_the_gate_and_never_slides(at: Vector3 = use_parameters([
	Vector3(1.9, 0.8, -0.3), Vector3(-2.3, 0.8, 0.4), Vector3(1.6, 0.6, 1.9), Vector3(0.3, 0.3, 1.6), Vector3(0.2, 0.4, -1.6), Vector3(-0.5, 0.4, 2.9),
])) -> void:
	var map := await _map()
	var gate := map.get_node(^"Bathhouse/Spring/GateSpot")
	var player: Player = map.get_node(^"Player")
	Missions.load_state(_at_step(3))
	Inventory.add(MALLET, 1)
	Missions._popups.clear()
	player.global_position = gate.fields.water_gate.to_global(at)
	await wait_physics_frames(30)
	gate.start_dialogue(player)
	var last := player.global_position
	var fastest := 0.0
	var turned := 0.0
	var yaw := player.armature.rotation.y
	var tick := Engine.get_physics_frames()
	for i in 720:
		await wait_physics_frames(1)
		var ticks := Engine.get_physics_frames() - tick
		tick += ticks
		if Missions.step_number(QUEST) == 4:
			break
		fastest = maxf(fastest, ((player.global_position - last) * Vector3(1, 0, 1)).length() / ticks)
		turned = maxf(turned, absf(angle_difference(yaw, player.armature.rotation.y)) / ticks)
		last = player.global_position
		yaw = player.armature.rotation.y
	assert_eq(Missions.step_number(QUEST), 4, "broken")
	assert_lt(fastest * Engine.physics_ticks_per_second, player.walk_speed() * 1.05, "no faster than a walk")
	assert_lt(turned, 0.2, "turns, never snaps")
	var spot: Vector3 = gate.fields.water_gate.to_local(last)
	assert_between(spot.x, -2.4, -1.7, "on the bank beside the gate")
	assert_between(spot.z, 1.0, 1.6)
	assert_gt(last.y, gate.fields.point_at(8.0).y + 0.1, "above the water")
	var to_wedge: Vector3 = (gate.fields.water_gate.get_node(^"Wedge").global_position - last) * Vector3(1, 0, 1)
	assert_gt((-player.armature.global_basis.z).dot(to_wedge.normalized()), 0.9, "faces the wedge")
	assert_true(await wait_until(func() -> bool: return not player.is_talking, 3.0), "free again")


func test_water_is_waded_and_splashes() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var fresh := map.get_node(^"Stream/FreshWater")
	var player: Player = map.get_node(^"Player")
	var tub: Vector3 = map.get_node(^"Bathhouse/Tubs/Tub1").global_position
	for stop: Array in [[Vector3(101.0, 6.4, 344.5), false, 0.5], [Vector3(101.0, 6.4, 344.5), true, 0.5], [tub + Vector3.UP * 1.2, false, 0.35], [Vector3(140.8, 5.9, 353.3), true, 0.2], [Vector3(140.8, 5.9, 353.3), false, 0.08], [Vector3(331.2, 45.5, 162.6), false, 0.0]]:
		fields.set(&"flooded", stop[1])
		player.velocity = Vector3.ZERO
		player.global_position = stop[0] + Vector3.UP * 0.6
		fresh.crown.hide()
		assert_true(await wait_until(func() -> bool: return fresh.crown.visible, 2.0), "splash at %s" % [stop[0]])
		await wait_physics_frames(20)
		var level: float = fresh.level_at(player.global_position)
		assert_gt(level - player.global_position.y, stop[2], "sinks in at %s" % [stop[0]])
		assert_eq(player._floor_sound(), player.step_water_sound)
	player.global_position = map.get_node(^"Bathhouse/GiantAkaname").global_position + Vector3(4, 1, 6)
	await wait_physics_frames(20)
	assert_false(player._is_wading(), "dry on the tiles")


func test_he_can_jump_out_of_the_tub() -> void:
	var map := await _map()
	var player: Player = map.get_node(^"Player")
	var tub: Vector3 = map.get_node(^"Bathhouse/Tubs/Tub1").global_position
	for turn in 4:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 4.0)
		player.velocity = Vector3.ZERO
		player.global_position = tub + Vector3.UP * 0.4
		await wait_physics_frames(15)
		player.velocity = way * 2.0 + Vector3.UP * player.jump_velocity()
		player.state_machine.change_state(&"Fall")
		for i in 70:
			player.velocity.x = way.x * 3.0
			player.velocity.z = way.z * 3.0
			await wait_physics_frames(1)
		assert_gt(((player.global_position - tub) * Vector3(1, 0, 1)).length(), 1.2, "out of the tub")


func test_frogs_only_dive_where_water_is() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var spring := map.get_node(^"Bathhouse/Animals/Frogs1")
	var farm := map.get_node(^"RiceFields/Animals/Frogs1")
	fields.set(&"flooded", false)
	var wet := 0
	for x in range(-5, 6):
		for z in range(-5, 6):
			assert_false(farm.is_wet(farm.global_position + Vector3(x, 0, z)), "dry field")
			var at: Vector3 = spring.global_position + Vector3(x, 0, z) * 1.2
			if spring.is_wet(at):
				wet += 1
				assert_gt(map.get_node(^"Stream/FreshWater").level_at(at), spring.ground_height(at) + 0.05)
	assert_gt(wet, 3, "the foul pool is water")
	fields.set(&"flooded", true)
	assert_true(range(-5, 6).any(func(x: int) -> bool: return farm.is_wet(farm.global_position + Vector3(x, 0, 0)) or farm.is_wet(farm.global_position + Vector3(0, 0, x))), "flooded field")
