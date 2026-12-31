extends GutTest


func _top(scene: String, x: float, z: float) -> float:
	var place: Node3D = (load(scene) as PackedScene).instantiate()
	add_child(place)
	await wait_physics_frames(2)
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 12.0, z), Vector3(x, -1.0, z), 1)
	var hit := place.get_world_3d().direct_space_state.intersect_ray(query)
	place.free()
	return -99.0 if hit.is_empty() else (hit["position"] as Vector3).y


func _under_roof(scene: String, x: float, z: float) -> float:
	var place: Node3D = (load(scene) as PackedScene).instantiate()
	add_child(place)
	await wait_physics_frames(2)
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 1.8, z), Vector3(x, -1.0, z), 1)
	var hit := place.get_world_3d().direct_space_state.intersect_ray(query)
	place.free()
	return -99.0 if hit.is_empty() else (hit["position"] as Vector3).y


func test_the_smithy_floor_carries_the_hero() -> void:
	assert_almost_eq(await _under_roof("res://assets/village/forge.tscn", 0.6, 0.0), 0.1, 0.02)


func test_the_handle_of_the_bellows_is_solid() -> void:
	assert_gt(await _under_roof("res://assets/village/forge.tscn", -0.9, -1.2), 0.4)


func test_roofs_are_solid_where_they_are_seen() -> void:
	assert_almost_eq(await _top("res://assets/village/house_long.tscn", -1.5, -0.65), 4.35, 0.05, "ridge")
	assert_almost_eq(await _top("res://assets/village/house_l_b.tscn", -1.52, 1.5), 4.79, 0.05, "ridge of the wing")
	assert_almost_eq(await _top("res://assets/village/house_l_b.tscn", 0.1, 0.7), 3.19, 0.08, "eaves")
	assert_almost_eq(await _top("res://assets/village/chief_house.tscn", 3.2, -1.1), 3.56, 0.12, "side of the lower roof")


func test_the_umbrella_stops_a_jump() -> void:
	assert_gt(await _top("res://assets/village/square/tea_seat.tscn", 0.8, 0.3), 1.6)
