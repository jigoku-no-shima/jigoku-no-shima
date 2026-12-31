extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const FROGS := preload("res://characters/animals/frog_spot.tscn")
const GATE := preload("res://assets/bathhouse/water_gate.tscn")
const PROP_BARRIER := preload("res://systems/combat/prop_barrier.tscn")
const VEIL_WALLS := preload("res://levels/map/veil_walls.gd")
const WALL := preload("res://assets/bathhouse/bay_whole.tscn")
const CLIMBED := 2.6
const FREE_FLOOR := 11.0


func _map() -> Node3D:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	return map


func test_one_property_switches_the_water() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	var gate := map.get_node(^"Bathhouse/Spring/WaterGate")
	for wet: bool in [true, false, true]:
		fields.set(&"flooded", wet)
		await wait_physics_frames(2)
		for paddy in map.get_node(^"RiceFields/Paddies").get_children():
			if not String(paddy.name).begins_with("Paddy"):
				continue
			assert_eq(paddy.get_node(^"Water").visible, wet)
			assert_eq(paddy.get_node(^"GreenRice").visible, wet)
			assert_eq(paddy.get_node(^"Mud").visible, not wet)
			assert_eq(paddy.get_node(^"DryRice").visible, not wet)
		for path: NodePath in [^"Stream/West", ^"Stream/East", ^"Bathhouse/Spring/CleanWater", ^"RiceFields/Animals/Frogs1"]:
			assert_eq(map.get_node(path).visible, wet, str(path))
		for path: NodePath in [^"Stream/WestTrickle", ^"Stream/EastTrickle", ^"Bathhouse/Spring/FoulWater"]:
			assert_eq(map.get_node(path).visible, not wet, str(path))
		assert_eq(map.get_node(^"RiceFields/Animals/Frogs1").can_process(), wet)
		assert_eq(gate.get(&"open"), wet)
		assert_eq((gate.get_node(^"Boards") as CollisionShape3D).disabled, wet)
		assert_eq(map.get_node(^"RiceFields/WaterWheel").get(&"turning"), wet)


func test_the_water_runs_down_and_then_fills_the_fields() -> void:
	var map := await _map()
	var fields := map.get_node(^"RiceFields")
	fields.set(&"flooded", false)
	var pour: Tween = fields.call(&"pour", 0.4)
	assert_true(map.get_node(^"Bathhouse/Spring/WaterGate").get(&"open"))
	assert_true(map.get_node(^"Stream/West").visible)
	assert_false(fields.get(&"flooded"))
	await pour.finished
	assert_true(fields.get(&"flooded"))
	assert_true(map.get_node(^"RiceFields/Paddies/Paddy1/Water").visible)


func test_every_field_holds_shallow_water_above_the_sea() -> void:
	var map := await _map()
	var data := (map.get_node(^"Terrain3D") as Terrain3D).data
	var sea := (map.get_node(^"Sea") as Node3D).global_position.y
	for paddy in map.get_node(^"RiceFields/Paddies").get_children():
		var water := paddy.get_node_or_null(^"Water") as CSGPolygon3D
		if water == null or paddy is Path3D:
			continue
		var level := water.global_position.y + water.depth
		assert_gt(level, sea + 1.0)
		for rice: Node3D in paddy.get_node(^"GreenRice").get_children():
			var deep := level - data.get_surface_height(rice.global_position)
			assert_between(deep, 0.02, 0.4, "%s %s" % [paddy.name, rice.name])


func test_the_arena_is_round_level_and_free() -> void:
	var map := await _map()
	var shape := map.get_node(^"Bathhouse/Arena/Shape") as CollisionShape3D
	var middle := shape.global_position
	var data := (map.get_node(^"Terrain3D") as Terrain3D).data
	var level := data.get_surface_height(middle)
	for ring in range(1, 12):
		for turn in 24:
			var at := middle + Vector3(ring, 0, 0).rotated(Vector3.UP, TAU * turn / 24.0)
			assert_almost_eq(data.get_surface_height(at), level, 0.05)
	for body: StaticBody3D in map.get_node(^"Bathhouse").find_children("*", "StaticBody3D", true, false):
		if body.get_parent() is ArenaBarrier:
			continue
		if body.name == &"Drain":
			var grate := body.get_node(^"Grate") as CollisionShape3D
			assert_lt(grate.position.y + (grate.shape as CylinderShape3D).height / 2.0, 0.05, "the drain lies flat")
			continue
		assert_gt(Vector2(body.global_position.x - middle.x, body.global_position.z - middle.z).length(), FREE_FLOOR, body.name)


func test_the_ring_wall_leaves_the_arena_inside() -> void:
	var state := MAP.get_state()
	var radius := 0.0
	var piece: PackedScene
	for i in state.get_node_count():
		if str(state.get_node_path(i)) == "./Bathhouse/Arena/Barrier":
			for k in state.get_node_property_count(i):
				if state.get_node_property_name(i, k) == &"radius":
					radius = state.get_node_property_value(i, k)
				elif state.get_node_property_name(i, k) == &"piece":
					piece = state.get_node_property_value(i, k)
	var barrier: PropBarrier = PROP_BARRIER.instantiate()
	barrier.radius = radius
	barrier.piece = piece
	var map := MAP.instantiate()
	var cylinder := (map.get_node(^"Bathhouse/Arena/Shape") as CollisionShape3D).shape as CylinderShape3D
	assert_gt(barrier.wall_face(), cylinder.radius + 0.35)
	var middle := (map.get_node(^"Bathhouse/Arena/Shape") as Node3D).position
	var climbable := 0
	for bay: Node3D in map.get_node(^"Bathhouse/Hall").get_children():
		if bay.scene_file_path == WALL.resource_path:
			climbable += 1
			var face := Vector2(bay.position.x - middle.x, bay.position.z - middle.z).length() - 0.07
			assert_lt(face, barrier.wall_face(), "%s stands behind the ring" % bay.name)
			assert_gt(face, CLIMBED * 2.0)
	assert_gt(climbable, 2)
	map.free()
	barrier.free()


func test_walls_clear_the_view_of_the_player() -> void:
	var hall: Node3D = VEIL_WALLS.new()
	var wall: Node3D = WALL.instantiate()
	hall.add_child(wall)
	add_child_autofree(hall)
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_child_autofree(player)
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	player.global_position = Vector3(0, 0, 0.5)
	camera.global_position = Vector3(0.5, 1.5, -2.4)
	hall._process(1.0)
	var mesh := wall.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_gt(float(mesh.get_instance_shader_parameter(&"veil")), 0.5)
	camera.global_position = Vector3(0.5, 1.5, 3.5)
	hall._process(1.0)
	assert_eq(float(mesh.get_instance_shader_parameter(&"veil")), 0.0)


func test_a_frog_flees_into_the_water() -> void:
	var spot := FROGS.instantiate() as AnimalSpot
	spot.get_node(^"Check").autostart = false
	spot.set(&"water", 0.5)
	add_child_autofree(spot)
	spot._wake()
	var frog := spot.animals()[0]
	frog.global_position = Vector3.ZERO
	frog.scare(Vector3(0, 0, 1), Vector3.ZERO)
	assert_true(frog.is_busy())
	for i in 20:
		frog._process(0.05)
	assert_false(frog.get_node(^"Model").visible, "dived")
	for i in 40:
		frog._process(0.05)
	assert_true(frog.gone)


func test_a_frog_on_land_hops_away() -> void:
	var spot := FROGS.instantiate() as AnimalSpot
	spot.get_node(^"Check").autostart = false
	spot.set(&"water", -5.0)
	add_child_autofree(spot)
	spot._wake()
	var frog := spot.animals()[0]
	frog.global_position = Vector3.ZERO
	frog.scare(Vector3(0, 0, 1), Vector3.ZERO)
	for i in 60:
		frog._process(0.05)
	assert_lt(frog.global_position.z, -1.0)
	assert_false(frog.gone)
	assert_almost_eq(frog.global_position.y, 0.0, 0.01)


func test_water_shows_the_sky_of_the_moment() -> void:
	var map := await _map()
	var day_night := map.get_node(^"DayNight")
	var mirror := map.get_node(^"Stream/SkyMirror")
	var look: ShaderMaterial = mirror.get(&"looks")[0]
	var camera := Camera3D.new()
	map.add_child(camera)
	camera.make_current()
	day_night.call(&"set_day")
	await wait_process_frames(2)
	mirror.call(&"_match")
	var day: Vector3 = look.get_shader_parameter(&"air_top")
	day_night.call(&"set_night")
	await wait_process_frames(2)
	mirror.call(&"_match")
	var night: Vector3 = look.get_shader_parameter(&"air_top")
	assert_gt(day.length(), night.length())


func test_lily_pads_make_way_and_drift_back() -> void:
	var pads: Node3D = load("res://assets/bathhouse/lily_pads.tscn").instantiate()
	add_child_autofree(pads)
	var wader := Node3D.new()
	wader.add_to_group(&"player")
	wader.position = Vector3(0.1, -0.5, 0.1)
	add_child_autofree(wader)
	await wait_physics_frames(30)
	for i in pads._pads.size():
		var gap: Vector3 = (pads._pads[i].position - wader.position) * Vector3(1.0, 0.0, 1.0)
		assert_gt(gap.length(), pads._sizes[i], "%s lets him through" % pads._pads[i].name)
	wader.position = Vector3(0.0, 0.0, 30.0)
	assert_true(await wait_until(func() -> bool: return not pads._moved, 5.0))
	for i in pads._pads.size():
		assert_almost_eq(pads._pads[i].position, pads._rests[i], Vector3.ONE * 0.01)


func test_the_broken_gate_is_solid_only_once_it_is_broken() -> void:
	var gate: Node3D = GATE.instantiate()
	add_child_autofree(gate)
	for open: bool in [false, true]:
		gate.set(&"open", open)
		await wait_physics_frames(2)
		for piece: String in ["Stub1", "Stub2", "Stub3", "Stub4", "Plank", "Plank2", "Log", "WedgeRestBody"]:
			assert_eq((gate.get_node(piece) as CollisionShape3D).disabled, not open, piece)
