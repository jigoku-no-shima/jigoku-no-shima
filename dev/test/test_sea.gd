extends GutTest

const STAGE := preload("res://ui/ending/ending_stage.gd")
const MAP := 512

var _map: Node3D


func before_all() -> void:
	_map = (load("res://levels/map/map.tscn") as PackedScene).instantiate()
	add_child(_map)
	await wait_process_frames(3)


func after_all() -> void:
	_map.free()


func _look() -> ShaderMaterial:
	return (_map.get_node("Sea/Near") as MeshInstance3D).material_override as ShaderMaterial


func test_the_baked_shore_matches_the_ground() -> void:
	var shore := (_look().get_shader_parameter(&"shore_map") as Texture2D).get_image()
	var data: Object = _map.get_node("Terrain3D").get(&"data")
	var level: float = _map.get_node("Sea").global_position.y
	var worst := 0.0
	for z in range(1, MAP - 1, 5):
		for x in range(1, MAP - 1, 5):
			var ground: float = data.get_surface_height(Vector3(x + 0.5, 0.0, z + 0.5))
			if not is_nan(ground):
				worst = maxf(worst, absf(clampf(ground - level, -3.0, 3.0) - shore.get_pixel(x, z).r))
	assert_lt(worst, 0.02, "bake again with dev/bake_sea.gd after sculpting")


func test_the_highest_wash_stops_at_the_beach() -> void:
	var shore := (_look().get_shader_parameter(&"shore_map") as Texture2D).get_image()
	var highest: float = _look().get_shader_parameter(&"wash_height") * 1.25 * 1.15
	var flooded: Array[Vector2i] = []
	for z in MAP:
		for x in MAP:
			var spot := shore.get_pixel(x, z)
			if spot.g < -9.0 and spot.r < highest:
				flooded.append(Vector2i(x, z))
	assert_eq(flooded, [] as Array[Vector2i])


func test_the_sea_keeps_its_height_and_its_way_back() -> void:
	assert_almost_eq((_map.get_node("Sea") as Node3D).global_position.y, 0.5431442, 0.0001)
	assert_not_null(_map.get_node_or_null("Sea/Return"))
	assert_gt((_map.get_node("Sea/Near") as MeshInstance3D).mesh.get_surface_count(), 0)


func test_the_ending_calms_the_sea_and_gives_it_back() -> void:
	var player := _map.get_node("Player") as Player
	var kazuo := _map.get_node("Village/NPCs/Kazuo") as NPC
	player.global_position = kazuo.global_position + kazuo.global_basis.z * 1.4
	var rest := _look()
	var stage: Node3D = STAGE.new()
	add_child(stage)
	stage.begin(player, kazuo)
	stage.show_at(26.0)
	assert_ne(_look(), rest)
	assert_almost_eq(float(_look().get_shader_parameter(&"wave_height")), 0.3, 0.001)
	assert_almost_eq(float(_look().get_shader_parameter(&"whitecaps")), 0.05, 0.001)
	stage.finish()
	stage.free()
	assert_eq(_look(), rest)
	assert_almost_eq(float(rest.get_shader_parameter(&"wave_height")), 1.8, 0.001)


func test_wading_makes_ripples_and_dry_land_does_not() -> void:
	var near := _map.get_node("Sea/Near") as MeshInstance3D
	var player := _map.get_node("Player") as Player
	player.set_physics_process(false)
	player.global_position = Vector3(168.0, 3.0, 460.0)
	near._ripples.fill(Vector4.ZERO)
	near._process(0.1)
	assert_true(Array(near._ripples).all(func(ripple: Vector4) -> bool: return ripple.w == 0.0))
	player.global_position = Vector3(213.0, near.global_position.y - 0.3, 476.0)
	near._process(0.1)
	assert_true(Array(near._ripples).any(func(ripple: Vector4) -> bool: return ripple.w > 0.0))
	player.set_physics_process(true)


func test_waves_run_to_the_land_from_every_side() -> void:
	var field := (_look().get_shader_parameter(&"sea_field") as Texture2D).get_image()
	var middle := Vector2(256.0, 256.0)
	for turn in 48:
		var out := Vector2.from_angle(turn * TAU / 48.0)
		var last := -INF
		for reach in range(330, 960, 30):
			var at := (out * reach / 2048.0 + Vector2(0.5, 0.5)) * field.get_width()
			var spot := field.get_pixel(int(at.x), int(at.y))
			assert_gt(spot.r, last, "farther out is farther from land, side %d at %d m" % [turn, reach])
			assert_gt(Vector2(spot.g, spot.b).dot(out), 0.3, "side %d at %d m" % [turn, reach])
			last = spot.r


func test_jumping_in_splashes_and_walking_in_does_not() -> void:
	var near := _map.get_node("Sea/Near") as MeshInstance3D
	var player := _map.get_node("Player") as Player
	player.set_physics_process(false)
	for fall: float in [0.4, 4.6]:
		player.velocity = Vector3(0.0, -fall, 0.0)
		player.global_position = Vector3(213.0, near.global_position.y + 0.3, 476.0)
		near._process(0.02)
		assert_false(near.crown.visible, "nothing in the air")
		player.global_position.y = near.global_position.y - 0.3
		near._process(0.02)
		assert_eq(near.crown.visible, fall > 2.0, "fell at %.1f m/s" % fall)
	near._process(near.CROWN_SECONDS)
	assert_false(near.crown.visible, "crown is gone")
	near._process(near.RING_SECONDS)
	assert_eq(near._ring.w, 0.0, "ring is gone")
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)


func test_a_jump_into_the_foam_splashes_and_one_on_dry_sand_does_not() -> void:
	var near := _map.get_node("Sea/Near") as MeshInstance3D
	var player := _map.get_node("Player") as Player
	var foam := Vector3(213.0, 0.0, 470.0)
	var shore := (_look().get_shader_parameter(&"shore_map") as Texture2D).get_image()
	for z in range(455, 480):
		if shore.get_pixel(213, z).r < 0.12:
			foam.z = z + 0.5
			break
	foam.y = near.global_position.y + 0.12
	player.set_physics_process(false)
	var seen := {true: 0, false: 0}
	for beat in 36:
		near._clock = beat * 0.4
		near.crown.hide()
		player.velocity = Vector3(0.0, -4.0, 0.0)
		player.global_position = foam + Vector3.UP
		near._process(0.0)
		player.global_position = foam
		near._process(0.0)
		var wet: bool = near.surface(foam) - near.FILM > foam.y
		seen[wet] += 1
		assert_eq(near.crown.visible, wet, "wave %d" % beat)
	assert_gt(seen[true], 0, "a wave reached it")
	assert_gt(seen[false], 0, "and drew back")
	near.crown.hide()
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)


func test_a_splash_has_the_color_of_its_water() -> void:
	var fresh := _map.get_node("Stream/FreshWater")
	var pond := Vector3(103.0, 6.0, 344.6)
	var fields := _map.get_node("RiceFields")
	var before: bool = fields.flooded
	fields.flooded = false
	assert_true(fresh.is_foul(pond))
	fields.flooded = true
	assert_gt(fresh.level_at(pond), 6.0)
	assert_false(fresh.is_foul(pond))
	fields.flooded = before
