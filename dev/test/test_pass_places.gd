extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const CHEST := preload("res://levels/map/islet_chest.gd")
const CANDLES: Array[String] = ["res://assets/pass/candle_one.tscn", "res://assets/pass/candle_three.tscn"]
const PLACES: Array[String] = ["FirstStones", "JizoRow", "StoneField", "TippedCart", "RoadBanners", "OldCamp", "Watchtower", "RopeGates", "HelmetRow", "LastLine", "CaveRoad", "EastLedge", "RoadCandles", "HoofPrints"]


func _count(terrain: Terrain3D, plant: String) -> int:
	var sum := 0
	for i in terrain.assets.get_mesh_count():
		if terrain.assets.get_mesh_asset(i).name != plant:
			continue
		for region: Terrain3DRegion in terrain.data.get_regions_active():
			for cell: Array in region.instances.get(i, {}).values():
				sum += cell[0].size()
	return sum


func test_the_tower_chest_and_the_old_one_keep_their_save_names() -> void:
	var map: Node3D = MAP.instantiate()
	var chest: Node3D = map.get_node("Pass/Watchtower/Chest")
	assert_eq(chest.get_script(), CHEST)
	assert_eq([chest.save_id, chest.coins, chest.item_id], ["pass_tower_chest", 40, &"shin_guards"])
	assert_eq(map.get_node("Pass/Chest").save_id, "pass_chest", "players have saves with this name")
	map.free()


func test_every_place_of_the_pass_stands_in_the_map() -> void:
	var map: Node3D = MAP.instantiate()
	for place in PLACES:
		assert_gt(map.get_node("Pass/" + place).get_child_count(), 0, place)
	map.free()


func test_the_brown_bushes_made_room_for_flowers_and_grass() -> void:
	var map: Node3D = MAP.instantiate()
	for node in map.find_children("*", "", true, false):
		if node.get_script() != null and not node.get_script().is_tool():
			node.set_script(null)
	add_child_autofree(map)
	await wait_physics_frames(3)
	var terrain: Terrain3D = map.get_node("Terrain3D")
	assert_eq(_count(terrain, "dry_scrub"), 0)
	for plant: String in ["spider_lily_a", "spider_lily_b", "pampas_a", "pampas_b", "dry_tuft", "edge_stone"]:
		assert_gt(_count(terrain, plant), 50, plant)


func test_candles_burn_by_day_and_shine_brighter_at_night() -> void:
	var air := Environment.new()
	var world := WorldEnvironment.new()
	world.environment = air
	add_child_autofree(world)
	for path in CANDLES:
		var candle: Node3D = load(path).instantiate()
		add_child_autofree(candle)
		var light: OmniLight3D = candle.get_node("Light")
		air.background_energy_multiplier = 1.0
		await wait_process_frames(2)
		var day := light.light_energy
		air.background_energy_multiplier = 0.3
		await wait_process_frames(2)
		assert_true(light.visible)
		assert_gt(day, 0.3, path)
		assert_gt(light.light_energy, day * 3.0, path)
