extends GutTest

const SLOTS: Array[String] = ["grass", "stone", "dirt", "forest_floor", "cave_stone", "dry_grass", "cliff", "sand"]


func test_every_ground_texture_keeps_its_slot_and_format() -> void:
	var assets := ResourceLoader.load("res://levels/map/terrain_assets.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as Terrain3DAssets
	assert_eq(assets.get_texture_count(), SLOTS.size())
	var first := assets.get_texture_asset(0).albedo_texture.get_image()
	for i in SLOTS.size():
		var texture := assets.get_texture_asset(i)
		assert_eq(texture.name, SLOTS[i])
		var image := texture.albedo_texture.get_image()
		assert_eq(image.get_size(), first.get_size(), SLOTS[i])
		assert_eq(image.get_format(), first.get_format(), "%s, or Terrain3D draws a checkerboard" % SLOTS[i])


func test_dead_trees_stand_on_the_mountain_top() -> void:
	var map: Node3D = load("res://levels/map/map.tscn").instantiate()
	for node in map.find_children("*", "", true, false):
		if node.get_script() != null and not (node.get_script() as Script).is_tool():
			node.set_script(null)
	add_child_autofree(map)
	await wait_physics_frames(3)
	var data := (map.get_node("Terrain3D") as Terrain3D).data
	var trees := map.get_node("Summit/MountainTop/DeadTrees").get_children()
	assert_gt(trees.size(), 10)
	for tree: Node3D in trees:
		var ground := data.get_surface_height(tree.global_position)
		assert_gt(ground, 80.0, tree.name)
		assert_between(ground - tree.global_position.y, 0.0, 3.4, "%s floats or is buried" % tree.name)
