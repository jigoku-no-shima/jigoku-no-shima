extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const FAST := 4.0

var _missions: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()


func after_all() -> void:
	Missions.load_state(_missions)


func before_each() -> void:
	_clear_dialogue()
	Missions.load_state({"active": []})
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40, 1, 40)
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child_autofree(ground)
	Engine.time_scale = FAST


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_clear_dialogue()


func _clear_dialogue() -> void:
	Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	for label in Dialogue.option_box.get_children():
		label.free()


func _until(done: Callable, seconds := 8.0) -> bool:
	return await Fixtures.wait_for(get_tree(), done, seconds)


func _player(at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = at
	return add_child_autofree(player)


func _villager(id: String, at := Vector3.ZERO) -> NPC:
	var npc: NPC = (load("res://characters/npcs/%s.tscn" % id) as PackedScene).instantiate()
	npc.position = at
	add_child_autofree(npc)
	return npc


func _smith() -> NPC:
	add_child_autofree((load("res://assets/village/forge.tscn") as PackedScene).instantiate())
	var step := (load("res://assets/village/step_block.tscn") as PackedScene).instantiate() as Node3D
	step.position = Vector3(-0.1, 0.1, 0.29)
	add_child_autofree(step)
	return _villager("tetsu", Vector3(-0.1, 0.3, 0.3))


func _pieces(job: Node) -> int:
	var seen := 1 if job._held.visible else 0
	for piece in job._pieces:
		seen += 1 if piece.visible else 0
	return seen


func _talk_and_leave(npc: NPC, player: Player) -> void:
	npc.start_dialogue(player)
	assert_true(await _until(func() -> bool: return Dialogue.active), "talks")
	await _until(func() -> bool: return false, 0.2)
	assert_false(npc.get_node(^"Work").body.live, "work rests in a talk")
	Dialogue._choose(0)
	assert_false(npc.is_talking())


func test_the_smith_takes_a_weapon_through_every_station() -> void:
	var npc := _smith()
	_player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_eq(_pieces(job), 3)
	var hottest := [0.0]
	for step: StringName in [&"to_trough", &"quench", &"to_rack", &"hang", &"take", &"to_crate", &"store", &"to_fire", &"heat", &"to_anvil", &"hammer"]:
		assert_true(await _until(func() -> bool:
			hottest[0] = maxf(hottest[0], job.heat)
			return job._job == step), step)
		assert_eq(_pieces(job), 3, "no weapon lost or doubled at %s" % step)
	assert_eq(job._at, 1, "the next weapon")
	assert_gt(hottest[0], 0.9)
	assert_eq(job._scale, [0.0, 1.0, 0.0] as Array[float], "only the raw iron in his hand is dark")
	assert_true(job._pieces[0].visible, "the finished one hangs")
	assert_almost_eq(npc.global_position.y, 0.3, 0.03, "back on his block")


func test_a_talk_at_any_station_lets_him_go_on(at: StringName = use_parameters([&"to_trough", &"quench", &"to_rack", &"hang", &"take", &"to_crate", &"store", &"to_fire", &"heat", &"to_anvil"])) -> void:
	var npc := _smith()
	var player := _player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_true(await _until(func() -> bool: return job._job == at, 22.0), "gets there")
	await _until(func() -> bool: return false, 0.15)
	await _talk_and_leave(npc, player)
	assert_true(await _until(func() -> bool: return job._job != at and job._job != &"quench" and job._job != &"to_trough", 14.0), "goes on")
	assert_true(await _until(func() -> bool: return job._job == &"hammer", 14.0), "and round to the anvil")
	assert_eq(_pieces(job), 3)


func test_the_blade_turns_only_with_his_hand() -> void:
	var npc := _smith()
	_player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	var skeleton: Skeleton3D = job.body.get_skeleton()
	var palm := skeleton.find_bone("hand.l")
	var tool := skeleton.find_bone("tool.l")
	var grip: Array[Transform3D] = []
	var most := [0.0, 0.0]
	var turned: Array[Vector3] = []
	job.body.modification_processed.connect(func() -> void:
		var now := (skeleton.get_bone_global_pose(palm).affine_inverse() * skeleton.get_bone_global_pose(tool)).orthonormalized()
		if grip.is_empty():
			grip.append(now)
		most[0] = maxf(most[0], now.basis.get_rotation_quaternion().angle_to(grip[0].basis.get_rotation_quaternion()))
		most[1] = maxf(most[1], now.origin.distance_to(grip[0].origin))
		turned.append(skeleton.get_bone_global_pose(tool).basis.z.normalized()))
	assert_true(await _until(func() -> bool: return job._job == &"to_rack", 14.0))
	assert_lt(most[0], 0.02, "never turns in his fist")
	assert_lt(most[1], 0.002, "never slides in his fist")
	assert_true(turned.any(func(flat: Vector3) -> bool: return absf(flat.y) < 0.2) and turned.any(func(flat: Vector3) -> bool: return absf(flat.y) > 0.9), "flat and on its back")


func test_the_hammer_stays_on_the_anvil_while_he_is_away() -> void:
	var npc := _smith()
	var player := _player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_true(job._hammer_mesh.visible and not job._laid.visible)
	assert_true(await _until(func() -> bool: return job._job == &"to_trough"))
	assert_true(job._laid.visible and not job._hammer_mesh.visible)
	job.heat = 0.0
	assert_true(await _until(func() -> bool: return job._job == &"hammer", 20.0))
	assert_true(await _until(func() -> bool: return job._hammer_mesh.visible and not job._laid.visible))
	await _talk_and_leave(npc, player)
	job.heat = 0.1
	assert_true(await _until(func() -> bool: return job._job == &"to_fire"))
	assert_true(job._laid.visible and not job._hammer_mesh.visible, "laid down before he goes to the fire")


func test_iron_gone_cold_in_a_talk_goes_back_to_the_fire() -> void:
	var npc := _smith()
	var player := _player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	await _talk_and_leave(npc, player)
	job.heat = 0.1
	assert_true(await _until(func() -> bool: return job._job == &"heat"))


func test_a_long_talk_on_the_way_to_the_anvil_sends_him_back_to_the_fire() -> void:
	var npc := _smith()
	_player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_true(await _until(func() -> bool: return job._job == &"to_anvil", 22.0))
	job.heat = 0.1
	assert_true(await _until(func() -> bool: return job._job == &"to_fire"), "no blows on cold iron")
	assert_true(await _until(func() -> bool: return job._job == &"hammer", 14.0))
	assert_gt(job.heat, 0.6)


func test_a_blade_without_scale_goes_dark_in_the_water_too() -> void:
	var npc := _smith()
	_player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	job._scale[0] = 0.0
	assert_true(await _until(func() -> bool: return job._job == &"quench", 14.0))
	assert_gt(job.heat, 0.1, "still glows when he gets there")
	assert_true(await _until(func() -> bool: return job._job == &"to_rack"))
	assert_eq(job.heat, 0.0)


func test_he_waits_for_someone_in_his_way() -> void:
	var npc := _smith()
	var player := _player(Vector3(0.62, 0.15, 0.85))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_true(await _until(func() -> bool: return job._job == &"to_trough"))
	await _until(func() -> bool: return false, 1.0)
	assert_eq(job._job, &"to_trough")
	assert_gt(Vector2(npc.global_position.x - player.global_position.x, npc.global_position.z - player.global_position.z).length(), 0.3)
	player.global_position = Vector3(4, 0.1, 5)
	assert_true(await _until(func() -> bool: return job._job == &"quench"))


func test_with_a_lantern_to_give_he_stays_at_the_anvil() -> void:
	Missions.load_state({"active": ["lantern_night"]})
	var npc := _smith()
	_player(Vector3(4, 0.1, 5))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_eq(Missions.waits_for(&"tetsu"), &"lantern_night")
	await _until(func() -> bool: return false, 4.0)
	assert_eq(job._job, &"hammer")
	assert_almost_eq(npc.global_position.x, -0.1, 0.02)


func test_the_farmer_moves_along_and_the_ground_closes_again() -> void:
	var npc := _villager("farmer")
	_player(Vector3(0, 0.05, 6))
	var job := npc.get_node(^"Work")
	var marks := npc.get_node(^"HoeMarks")
	assert_true(await _until(func() -> bool: return marks._earth != null))
	var hole: Vector3 = marks._clods.global_position
	assert_true(marks._earth.is_open_at(hole))
	assert_true(await _until(func() -> bool: return npc.global_position.z < -0.7, 12.0), "steps back along the row")
	assert_almost_eq(npc.global_position.x, 0.0, 0.03)
	assert_almost_eq(absf(angle_difference(npc.rotation.y, 0.0)), 0.0, 0.05, "face to his work")
	marks._earth._now += 60.0
	assert_false(marks._earth.is_open_at(hole), "closed")
	job._row = job.PLACES - 1
	assert_true(await _until(func() -> bool: return job._job == &"round", 12.0))
	assert_true(await _until(func() -> bool: return job._job == &"dig" and npc.global_position.length() < 0.1, 12.0), "starts again")


func test_hisako_sweeps_leaves_off_the_porch_and_comes_back() -> void:
	var npc := _villager("hisako")
	_player(Vector3(3, 0.05, 3))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	var before: int = job.leaves.on_porch()
	assert_gt(before, 20)
	assert_true(await _until(func() -> bool: return job._job == &"look", 10.0))
	assert_lt(job.leaves.on_porch(), before)
	assert_true(await _until(func() -> bool: return job._job == &"wait", 10.0))
	assert_lt(npc.global_position.length(), 0.1)


func test_a_talk_on_the_way_lets_them_go_on(id: String = use_parameters(["farmer", "hisako"])) -> void:
	var npc := _villager(id)
	var player := _player(Vector3(2.0, 0.1, 2.0))
	await wait_process_frames(3)
	var job := npc.get_node(^"Work")
	assert_true(await _until(func() -> bool: return job.is_walking(), 12.0))
	await _talk_and_leave(npc, player)
	var from := npc.global_position
	assert_true(await _until(func() -> bool: return npc.global_position.distance_to(from) > 0.12, 12.0))


func test_the_trough_boils_when_a_blade_starts_the_steam() -> void:
	var forge := add_child_autofree((load("res://assets/village/forge.tscn") as PackedScene).instantiate()) as Node3D
	var trough := forge.get_node(^"SmithTrough")
	var age := func() -> float: return trough.water.get_shader_parameter(&"dip_age")
	await wait_process_frames(3)
	assert_gt(age.call(), 7.0, "calm")
	assert_eq((forge.get_node(^"Details/forge_details") as MeshInstance3D).get_surface_override_material(5), trough.water)
	(trough.get_node(^"Steam") as GPUParticles3D).restart()
	assert_true(await _until(func() -> bool: return age.call() < 2.0))
	assert_true(await _until(func() -> bool: return age.call() > 7.0, 12.0), "calm again")
