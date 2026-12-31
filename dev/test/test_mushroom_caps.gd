extends GutTest

const CAPS := {
	"res://assets/cave/mushroom_big.tscn": [Vector3(-0.05, 0, -0.17), 0.45, 1.8],
	"res://assets/cave/mushroom_tall.tscn": [Vector3.ZERO, 0.75, 2.23],
}


func test_the_painted_cap_lies_where_the_solid_cap_is() -> void:
	for path: String in CAPS:
		var piece := await _place(path)
		var middle: Vector3 = CAPS[path][0]
		var reach: float = CAPS[path][1]
		var mesh := piece.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var shape := mesh.mesh.generate_triangle_mesh()
		for spot: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var from := middle + spot * reach + Vector3.UP * 5.0
			var seen := shape.intersect_ray(from, Vector3.DOWN)
			var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1)
			var solid := piece.get_world_3d().direct_space_state.intersect_ray(query)
			assert_false(seen.is_empty() or solid.is_empty(), path)
			if not seen.is_empty() and not solid.is_empty():
				assert_almost_eq(float(seen["position"].y), float(solid["position"].y), 0.16, "%s %s" % [path, spot])
		piece.free()


func test_a_body_lands_and_stays_on_the_caps() -> void:
	for path: String in CAPS:
		var piece := await _place(path)
		var body := CharacterBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.position.y = 1.0
		body.add_child(shape)
		add_child(body)
		body.global_position = (CAPS[path][0] as Vector3) + Vector3.UP * 3.2
		for i in 90:
			body.velocity.y -= 0.2
			body.move_and_slide()
			await get_tree().physics_frame
		assert_true(body.is_on_floor(), path)
		assert_almost_eq(body.global_position.y, float(CAPS[path][2]), 0.12, path)
		body.free()
		piece.free()


func _place(path: String) -> Node3D:
	var piece: Node3D = (load(path) as PackedScene).instantiate()
	add_child(piece)
	await wait_physics_frames(2)
	return piece
