extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const WAY: Array[Vector3] = [Vector3(209, 0, 139), Vector3(226, 0, 137), Vector3(262, 0, 131), Vector3(296, 0, 125), Vector3(312, 0, 116), Vector3(313, 0, 101)]


func _on_the_way(body: Object) -> bool:
	return body is Node and String((body as Node).get_path()).contains("/Summit/Trail/")


func test_the_way_to_the_gate_stays_free() -> void:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	assert_gt(map.get_node(^"Summit/Trail").find_children("*", "StaticBody3D", true, false).size(), 20)
	var space := map.get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = SphereShape3D.new()
	room.shape.radius = 1.5
	for i in WAY.size() - 1:
		for step in 40:
			var at := WAY[i].lerp(WAY[i + 1], step / 40.0)
			at.y = (map.get_node(^"Terrain3D") as Terrain3D).data.get_height(at) + 1.6
			room.transform.origin = at
			for hit in space.intersect_shape(room):
				assert_false(_on_the_way(hit["collider"]), "%s is in the way at %s" % [hit["collider"], at])


func test_the_trail_stays_out_of_the_arena() -> void:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(1)
	for piece: Node3D in map.get_node(^"Summit/Trail").find_children("*", "StaticBody3D", true, false):
		assert_gt(piece.global_position.z, 103.0, str(piece.name))


func test_the_night_lamps_are_off_until_dark_and_cast_no_shadows() -> void:
	var map: Node3D = autofree(MAP.instantiate())
	var lamps := map.get_node(^"Summit/Trail/NightLamps").get_children()
	assert_eq(lamps.size(), 5)
	for lamp: OmniLight3D in lamps:
		assert_true(lamp.is_in_group(&"night_lamp"), str(lamp.name))
		assert_false(lamp.visible, str(lamp.name))
		assert_false(lamp.shadow_enabled, str(lamp.name))
