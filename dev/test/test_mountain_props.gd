extends GutTest

const MAP := preload("res://levels/map/map.tscn")


func _top(path: String, spot: Vector3, height: float) -> void:
	var piece: Node3D = load(path).instantiate()
	add_child_autofree(piece)
	await wait_physics_frames(2)
	var query := PhysicsRayQueryParameters3D.create(piece.to_global(Vector3(spot.x, 6.0, spot.z)), piece.to_global(Vector3(spot.x, -1.0, spot.z)), 1)
	var hit := piece.get_world_3d().direct_space_state.intersect_ray(query)
	assert_false(hit.is_empty(), path)
	if not hit.is_empty():
		assert_almost_eq(float(hit["position"].y), height, 0.12, path)
	piece.free()


func test_what_looks_solid_is_solid() -> void:
	await _top("res://assets/summit/trail/ash_heap.tscn", Vector3(0, 0, 0), 0.55)
	await _top("res://assets/summit/trail/ash_heap.tscn", Vector3(2.0, 0, -1.2), 0.37)
	await _top("res://assets/summit/trail/ember_tree.tscn", Vector3(1.2, 0, 0), 0.27)
	await _top("res://assets/cave/mushroom_big.tscn", Vector3(-0.05, 0, -0.17), 1.8)
	await _top("res://assets/cave/mushroom_cluster_big.tscn", Vector3(0, 0, -0.03), 0.4)
	await _top("res://assets/pass/rope_gate_smashed.tscn", Vector3(1.45, 0, 0.55), 0.05)
	await _top("res://assets/summit/lava_rock_small.tscn", Vector3(0, 0, 0), 0.25)
	await _top("res://assets/pass/rope_gate_torn.tscn", Vector3(-0.95, 0, 0.7), 0.24)
	await _top("res://assets/pass/rope_gate_whole.tscn", Vector3(3.75, 0, -0.35), 0.34)
	await _top("res://assets/beach/shore_rock_small.tscn", Vector3(0, 0, 0), 0.25)
	await _top("res://assets/village/crop_row_pumpkin.tscn", Vector3(-1.25, 0, 0), 0.41)
	await _top("res://assets/forest/stump_a.tscn", Vector3(0.1, 0, 0.1), 0.45)
	await _top("res://assets/forest/stump_b.tscn", Vector3(0.1, 0, 0.1), 1.0)
	await _top("res://assets/cave/mushroom_cluster.tscn", Vector3(0, 0, 0), 0.4)
	await _top("res://assets/cave/mushroom_tall.tscn", Vector3(0.63, 0, 0.29), 2.23)
	await _top("res://assets/cave/mushroom_shelf.tscn", Vector3(0, 0, 0.17), 0.96)
	await _top("res://assets/cave/wall_chain.tscn", Vector3(0, 0, 0.1), 0.16)
	await _top("res://assets/cave/bone_pile.tscn", Vector3(-0.4, 0, -0.22), 0.22)
	await _top("res://assets/pass/candle_one.tscn", Vector3(0, 0, 0), 0.24)
	await _top("res://assets/pass/banner_snapped.tscn", Vector3(1.5, 0, -0.35), 0.45)
	await _top("res://assets/pass/spears_snapped.tscn", Vector3(0.1, 0, 0.7), 0.1)
	await _top("res://assets/pass/cart_tipped.tscn", Vector3(-1.75, 0, 1.46), 0.24)


func test_the_rope_stops_where_it_is_seen() -> void:
	var gate: Node3D = load("res://assets/pass/rope_gate_torn.tscn").instantiate()
	add_child_autofree(gate)
	await wait_physics_frames(2)
	for z: float in [-0.1, 1.3]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(-1.5, 3.0, z), Vector3(-1.5, -0.2, z), 1)
		assert_true(gate.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "beside the rope at %s" % z)


func test_the_skull_has_no_way_in_under_the_eyes() -> void:
	var skull: Node3D = load("res://assets/summit/trail/giant_skull.tscn").instantiate()
	add_child_autofree(skull)
	await wait_physics_frames(2)
	for z: float in [-1.0, 1.25]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(0.3, 1.0, z * 3.0), Vector3(0.3, 1.0, 0), 1)
		var hit := skull.get_world_3d().direct_space_state.intersect_ray(query)
		assert_almost_eq(absf(hit["position"].z), absf(z), 0.2)


func test_stump_steps_tree_roots_and_road_drains_are_solid() -> void:
	await _top("res://assets/forest/stump_a.tscn", Vector3(-0.19, 0, -0.07), 0.6)
	await _top("res://assets/forest/stump_b.tscn", Vector3(-0.17, 0, 0.1), 1.17)
	await _top("res://assets/forest/cedar_c.tscn", Vector3(-0.34, 0, -1.26), 0.17)
	await _top("res://assets/bathhouse/road_drain.tscn", Vector3(0, 0, 0), 0.58)


func test_every_small_lava_rock_and_ash_heap_of_the_map_is_solid() -> void:
	var map: Node3D = MAP.instantiate()
	for rock in map.get_node(^"Summit/Rocks").get_children():
		assert_true(rock is StaticBody3D, str(rock.name))
	for heap in map.get_node(^"Summit/Trail/Ash").get_children():
		assert_true(heap is StaticBody3D, str(heap.name))
	map.free()
