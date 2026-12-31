extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MAP := preload("res://levels/map/map.tscn")

var _missions: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()


func after_each() -> void:
	Input.action_release(&"forward")
	Missions.load_state({"active": []})


func after_all() -> void:
	Missions.load_state(_missions)


func _map(missions: Dictionary) -> Node3D:
	Missions.load_state(missions)
	Missions._popups.clear()
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	return map


func _turned(map: Node3D, seconds: float) -> float:
	var wheel: Node3D = map.get_node(^"RiceFields/WaterWheel/Model/wheel")
	var before := wheel.rotation.z
	await wait_seconds(seconds)
	return angle_difference(before, wheel.rotation.z)


func test_the_wheel_stands_still_until_the_gate_breaks() -> void:
	var map := await _map({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["shore_pests"]})
	assert_eq(await _turned(map, 1.0), 0.0)
	assert_false((map.get_node(^"Stream/East") as Node3D).visible)


func test_a_save_past_the_quest_has_water_everywhere() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var fields := map.get_node(^"RiceFields")
	assert_true(fields.get(&"flooded"))
	for path: NodePath in [^"Stream/West", ^"Stream/East", ^"Bathhouse/Spring/CleanWater", ^"RiceFields/Paddies/Paddy10/Water", ^"RiceFields/Paddies/Step6"]:
		assert_true((map.get_node(path) as Node3D).visible, str(path))
	for path: NodePath in [^"Stream/WestTrickle", ^"Bathhouse/Spring/FoulWater", ^"Bathhouse/Spring/Dam"]:
		assert_false((map.get_node(path) as Node3D).visible, str(path))
	assert_gt(float((map.get_node(^"Stream/East/Water") as GeometryInstance3D).get_instance_shader_parameter(&"front")), 5000.0)
	var turned := await _turned(map, 1.0)
	assert_ne(turned, 0.0, "the wheel turns")
	var east: Path3D = map.get_node(^"Stream/East")
	var wheel: Node3D = map.get_node(^"RiceFields/WaterWheel")
	var along := east.curve.get_closest_offset(east.to_local(wheel.global_position))
	var flow := east.curve.sample_baked(along + 0.5) - east.curve.sample_baked(along - 0.5)
	var paddle := (wheel.global_basis.z * signf(turned)).cross(Vector3.DOWN)
	assert_gt(paddle.normalized().dot(flow.normalized()), 0.9, "its paddles go with the stream")


func test_every_fall_ends_in_the_field_below() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var data: Object = map.get_node(^"Terrain3D").get(&"data")
	for flow: Array in map.get_node(^"RiceFields").FLOW:
		if not String(flow[2]).begins_with("Paddies"):
			continue
		var fall: Path3D = map.get_node("RiceFields/" + String(flow[2]))
		var water: CSGPolygon3D = map.get_node("RiceFields/Paddies/%s/Water" % flow[0])
		var length := fall.curve.get_baked_length()
		var foot := fall.to_global(fall.curve.sample_baked(length))
		assert_between(water.global_position.y - foot.y, -0.02, 0.1, "%s meets the water" % flow[2])
		assert_almost_eq(float((fall.get_node(^"Water") as GeometryInstance3D).get_instance_shader_parameter(&"fall_at")), length, 0.03)
		var drop := 0.45 if fall.has_node(^"Water/Drops") else 0.32
		for i in range(12, 23):
			var at := fall.to_global(fall.curve.sample_baked(length * i / 24.0))
			assert_between(at.y - float(data.call(&"get_surface_height", at)), 0.0, drop, "%s hugs the bank" % flow[2])


func test_the_sluices_show_their_water_only_when_it_runs() -> void:
	var map := await _map({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["shore_pests"]})
	var fields := map.get_node(^"RiceFields")
	var parts: Array[Node3D] = [map.get_node(^"Stream/SourceFall")]
	for number in range(1, 7):
		for part: String in ["", "/Drops", "/WetEarth"]:
			parts.append(fields.get_node("Paddies/Step%d/Water%s" % [number, part]))
	for part in parts:
		assert_false(part.is_visible_in_tree(), "%s, dry" % part.name)
	fields.set(&"flooded", true)
	for part in parts:
		assert_true(part.is_visible_in_tree(), "%s, running" % part.name)
	fields.set(&"flooded", false)
	for part in parts:
		assert_false(part.is_visible_in_tree(), "%s, dry again" % part.name)


func test_no_earth_shows_in_the_road_drains() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var data: Object = map.get_node(^"Terrain3D").get(&"data")
	for number in [1, 2]:
		var drain: Node3D = map.get_node("Stream/RoadDrain%d" % number)
		for back in range(0, 10):
			for side in range(-3, 4):
				var at := drain.to_global(Vector3(side * 0.25, 0.0, back * -0.2))
				assert_lt(float(data.call(&"get_surface_height", at)), at.y - 0.02, "drain %d, %.1f m in, %.2f m aside" % [number, back * 0.2, side * 0.25])


func test_the_pipes_are_open_from_end_to_end() -> void:
	for path: String in ["res://assets/rice/dike_pipe_log.glb", "res://assets/bathhouse/bamboo_spout.glb"]:
		var model: Node3D = (load(path) as PackedScene).instantiate()
		add_child_autofree(model)
		var bore: Array[Vector3] = [Vector3(0, -2, 0), Vector3(0, 2, 0)]
		if path.ends_with("bamboo_spout.glb"):
			bore = [Vector3(0.756, 0.982, 0), Vector3(-1.706, 1.458, 0)]
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var faces := mesh.mesh.get_faces()
			for i in range(0, faces.size(), 3):
				assert_null(Geometry3D.segment_intersects_triangle(bore[0], bore[1], faces[i], faces[i + 1], faces[i + 2]), path)


func test_nobody_gets_stuck_at_a_sluice(number: int = use_parameters([1, 2, 3, 4, 5, 6])) -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var data: Object = map.get_node(^"Terrain3D").get(&"data")
	var sluice: Node3D = map.get_node("RiceFields/Sluice%d" % number)
	var player: Player = map.get_node(^"Player")
	for turn in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 8.0)
		var from := sluice.global_position + way * 1.9
		from.y = float(data.call(&"get_surface_height", from)) + 0.1
		player.velocity = Vector3.ZERO
		player.global_position = from
		await _walk(player, -way, 1.3)
		var pressed := player.global_position
		await _walk(player, way, 0.9)
		assert_gt(((player.global_position - pressed) * Vector3(1, 0, 1)).length(), 1.0, "Sluice%d from side %d, stood at %s" % [number, turn, sluice.to_local(pressed)])


func _walk(player: Player, way: Vector3, seconds: float) -> void:
	player.spring_arm_pivot.rotation.y = player.yaw_toward(player.global_position + way)
	Input.action_press(&"forward")
	await wait_seconds(seconds)
	Input.action_release(&"forward")


func test_the_sluice_boards_are_solid() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	for number in range(1, 7):
		var sluice: Node3D = map.get_node("RiceFields/Sluice%d" % number)
		var ray := PhysicsRayQueryParameters3D.create(sluice.to_global(Vector3(0, 0.3, -0.7)), sluice.to_global(Vector3(0, 0.3, 0.7)), 1)
		var hit := map.get_world_3d().direct_space_state.intersect_ray(ray)
		assert_eq(hit.get("collider"), sluice, "Sluice%d" % number)


func test_loading_a_save_before_the_gate_after_a_later_one_dries_it_again() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	assert_true(map.get_node(^"RiceFields").get(&"flooded"))
	Missions.load_state({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["shore_pests"]})
	Missions._popups.clear()
	await wait_physics_frames(2)
	assert_false(map.get_node(^"RiceFields").get(&"flooded"))
	assert_false(map.get_node(^"Bathhouse/Spring/WaterGate").get(&"open"))
	assert_eq(await _turned(map, 0.5), 0.0, "still at once")


func test_pipes_carry_water_only_once_the_fields_are_full() -> void:
	var map := await _map({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["shore_pests"]})
	var fields := map.get_node(^"RiceFields")
	for flow: Array in fields.FLOW:
		if not String(flow[2]).begins_with("Pipes"):
			continue
		var pipe: Node3D = fields.get_node(String(flow[2]))
		var water: Node3D = pipe.get_node(^"Water")
		assert_false(water.visible, "dry before")
		fields.set(&"flooded", true)
		assert_true(water.visible, "runs after")
		fields.set(&"flooded", false)
		var above: float = (fields.get_node("Paddies/%s/Water" % flow[1]) as Node3D).global_position.y
		var below: float = (fields.get_node("Paddies/%s/Water" % flow[0]) as Node3D).global_position.y
		var tube := pipe.get_node(^"Pipe") as Node3D
		var ends: Array[Vector3] = [tube.to_global(Vector3(0, -1.75, 0)), tube.to_global(Vector3(0, 1.75, 0))]
		assert_gt(ends[0].y, ends[1].y, "%s runs downhill" % pipe.name)
		assert_between(above - ends[0].y, -0.08, 0.08, "%s: upper end at the water" % pipe.name)
		assert_gt(ends[1].y, below + 0.08, "%s: lower end above the water" % pipe.name)
		var stream := pipe.get_node(^"Water/Stream") as MeshInstance3D
		assert_gt((stream.transform * stream.get_aabb()).position.z, -1.75, "%s: no second water outside the upper end" % pipe.name)
		var splash := pipe.to_global(Vector3(0, 0, 2.1))
		for rice: MeshInstance3D in fields.get_node("Paddies/%s/GreenRice" % flow[0]).find_children("*", "MeshInstance3D", true, false):
			var roots: PackedVector2Array = rice.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			for root in roots:
				var at := rice.to_global(Vector3(root.x, 0, root.y))
				if Vector2(at.x - splash.x, at.z - splash.z).length() < 0.45:
					fail_test("%s: rice stands in the splash at %s" % [pipe.name, at])
					break


func test_the_wheel_starts_when_the_wave_touches_it() -> void:
	Missions.load_state({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["where_am_i", "seek_the_elder", "lost_kairi", "field_work", "shore_pests"]})
	Missions._popups.clear()
	var bag := Inventory.save_state()
	var game: Node = (load("res://game.tscn") as PackedScene).instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await wait_physics_frames(10)
	Inventory.add(&"wooden_mallet", 1)
	var gate := game.get_node(^"Map/Bathhouse/Spring/GateSpot")
	var fields: Node3D = gate.fields
	var wheel: Node3D = fields.get_node(^"WaterWheel/Model/wheel")
	var player: Player = game.get_node(^"Map/Player")
	player.global_position = fields.get(&"water_gate").to_global(Vector3(1.9, 0.7, -0.4))
	await wait_physics_frames(20)
	gate.start_dialogue(player)
	var still := wheel.rotation.z
	var touched := -1.0
	var moved := -1.0
	var clock := 0.0
	while clock < 40.0 and moved < 0.0:
		await get_tree().process_frame
		clock += get_process_delta_time()
		Missions._popups.clear()
		if touched < 0.0 and fields.reach() >= fields.wheel_reach():
			touched = clock
		if wheel.rotation.z != still:
			moved = clock
	gut.p("wave at the paddles after %.2f s, wheel moves after %.2f s" % [touched, moved])
	assert_gt(touched, 3.0, "the wave needs time to get there")
	assert_between(moved - touched, 0.0, 0.2, "turns when touched, not before")
	Input.action_press(&"ui_cancel")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not get_tree().get_first_node_in_group(Cutscene.GROUP).is_playing(), 5.0))
	Input.action_release(&"ui_cancel")
	assert_true(fields.get(&"flooded"))
	assert_true(fields.get_node(^"Pipes/Pipe1/Water").visible, "a skipped scene leaves the pipes running")
	assert_true(fields.get_node(^"WaterWheel").get(&"turning"))
	game.free()
	Inventory.load_state(bag)
	await wait_process_frames(2)


func test_the_wedge_is_solid_until_the_gate_opens() -> void:
	var map := await _map({"active": ["foul_water"], "steps": {"foul_water": 3}, "done": ["shore_pests"]})
	var gate: Node3D = map.get_node(^"Bathhouse/Spring/WaterGate")
	var at: Vector3 = (gate.get_node(^"Wedge") as Node3D).global_position
	var ray := PhysicsRayQueryParameters3D.create(at + gate.global_basis.x * -1.0, at, 1)
	ray.hit_from_inside = true
	assert_eq(map.get_world_3d().direct_space_state.intersect_ray(ray).get("collider"), gate)
	gate.set(&"open", true)
	await wait_physics_frames(3)
	assert_true((gate.get_node(^"WedgeBody") as CollisionShape3D).disabled)


func test_every_sluice_has_an_open_gap_over_its_water() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	for number in range(1, 7):
		var sluice: Node3D = map.get_node("RiceFields/Sluice%d" % number)
		var above := (map.get_node("RiceFields/Paddies/%s/Water" % ["Paddy1", "Paddy3", "Paddy4", "Paddy5", "Paddy7", "Paddy8"][number - 1]) as Node3D).global_position.y
		var gate: MeshInstance3D = sluice.get_node(^"Gate/sluice")
		var faces := gate.mesh.get_faces()
		for x: float in [-0.25, 0.0, 0.25]:
			for up: float in [0.03, 0.09, 0.15]:
				var from := gate.to_local(Vector3(sluice.global_position.x, above + up, sluice.global_position.z) + sluice.global_basis * Vector3(x, 0, -0.6))
				var to := from + Vector3(0, 0, 1.2)
				for i in range(0, faces.size(), 3):
					assert_null(Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]), "Sluice%d at %.2f, %.2f over the water" % [number, x, up])


func test_no_farm_fence_post_hangs_over_the_ground() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var data: Object = map.get_node(^"Terrain3D").get(&"data")
	for path: NodePath in [^"Village/Farm/Fence", ^"Village/Street/YardFences"]:
		for fence: Node3D in map.get_node(path).get_children():
			if not fence.scene_file_path.contains("farm_fence"):
				continue
			for mesh: MeshInstance3D in fence.find_children("*", "MeshInstance3D", true, false):
				var low := mesh.get_aabb().position.y
				for corner: float in ([-0.07, 0.07] as Array[float]):
					for side: float in ([-0.07, 0.07] as Array[float]):
						var foot := mesh.to_global(Vector3(-1.25 + side, low, corner))
						assert_lt(foot.y - float(data.call(&"get_surface_height", foot)), 0.03, str(map.get_path_to(fence)))


func test_the_player_stands_on_the_stones_of_the_sample_sluice() -> void:
	var map := await _map({"active": ["sticky_situation"], "done": ["shore_pests", "foul_water"]})
	var sluice: Node3D = map.get_node(^"RiceFields/Sluice1")
	for spot: Vector3 in [Vector3(-0.74, 0.5, 0.02), Vector3(0.75, 0.5, 0.04), Vector3(-0.66, 0.5, 0.82), Vector3(0.63, 0.5, 0.88), Vector3(-0.93, 0.5, 0.72)]:
		var from := sluice.to_global(spot)
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1)
		assert_eq(map.get_world_3d().direct_space_state.intersect_ray(ray).get("collider"), sluice, str(spot))
