extends GutTest

const Debris := preload("res://systems/combat/debris.gd")


func test_every_piece_fits_its_size() -> void:
	var size := Vector3(0.3, 0.8, 0.2)
	for kind: int in Debris.Kind.values():
		for variant in Debris.VARIANTS:
			var made := Debris.mesh(kind, size, variant)
			var box := made.get_aabb()
			assert_gt(made.get_faces().size(), 90, "more shape than a box")
			assert_between(box.size.y, size.y * 0.5, size.y * 1.15, "height of kind %d" % kind)
			assert_between(box.size.x, size.x * 0.4, size.x * 1.9, "width of kind %d" % kind)


func test_pieces_are_built_once() -> void:
	assert_same(Debris.mesh(Debris.Kind.CLOD), Debris.mesh(Debris.Kind.CLOD))


func test_bursts_leave_nothing_behind() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var burst := GroundBurst.spawn(root, Vector3.ZERO, 7.0, 3.5, 2.0)
	for part: GPUParticles3D in burst.get_children():
		assert_true(part.visibility_aabb.encloses(AABB(Vector3(-7, 0, -7), Vector3(14, 5, 14))), "a wide ring is not cut off at the screen edge")
	await wait_seconds(2.2)
	assert_false(is_instance_valid(burst))


func test_death_is_flakes_and_wisps_and_ends() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	DeathBurst.spawn(root, Vector3.UP)
	var burst := root.get_child(0)
	assert_eq(burst.find_children("*", "GPUParticles3D", true, false).size(), 1, "flakes")
	assert_eq(burst.find_children("*", "MeshInstance3D", true, false).size(), DeathBurst.WISPS.size(), "wisps")
	await wait_seconds(DeathBurst.FLUTTER_SECONDS + 0.5)
	assert_false(is_instance_valid(burst), "gone when the last flake is")
