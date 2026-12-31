extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const BATS := preload("res://assets/cave/bats.tscn")
const DRIP := preload("res://assets/cave/cave_drip.tscn")
const DARKNESS := preload("res://levels/map/cave_darkness.gd")
const TORCHES: Array[PackedScene] = [preload("res://assets/cave/torch_post.tscn"), preload("res://assets/cave/torch_wall.tscn")]
const GROUPS := {"Bats": 4, "Drips": 25, "Pools": 5, "Columns": 6, "GiantCrystals": 6, "BigMushrooms": 5, "GlowWorms": 8, "Bones": 6, "Ropes": 10, "Roots": 10, "Ferns": 20}

var _root: Node3D
var _player: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_player = Node3D.new()
	_player.add_to_group(&"player")
	_root.add_child(_player)


func _add_bats() -> Path3D:
	var bats := BATS.instantiate() as Path3D
	bats.curve = Curve3D.new()
	bats.curve.add_point(Vector3.ZERO)
	bats.curve.add_point(Vector3(0, -1, 8))
	bats.position = Vector3(0, 6, 0)
	bats.speed = 20.0
	_root.add_child(bats)
	return bats


func test_bats_hang_until_the_player_comes_near_then_fly_off_and_return() -> void:
	_player.position = Vector3(12, 0, 0)
	var bats := _add_bats()
	await wait_process_frames(5)
	assert_false(bats._flying)
	assert_true(bats._bats.visible)
	_player.position = Vector3(3, 0, 0)
	assert_true(await wait_until(func() -> bool: return bats._flying, 1.0), "scared")
	assert_true(await wait_until(bats.is_gone, 4.0), "gone at the end of the way")
	assert_false(bats._bats.visible)
	_player.position = Vector3(40, 0, 0)
	assert_true(await wait_until(func() -> bool: return bats._bats.visible, 1.0), "back once the player is far")
	assert_false(bats.is_gone())


func test_bats_ignore_a_player_on_another_floor() -> void:
	_player.position = Vector3(0, -14, 0)
	var bats := _add_bats()
	await wait_process_frames(5)
	assert_false(bats._flying)


func test_a_drip_hands_its_numbers_to_the_water() -> void:
	var drip := DRIP.instantiate()
	drip.fall = 4.5
	drip.period = 2.5
	_root.add_child(drip)
	var water := drip.get_node(^"Model/cave_drip") as MeshInstance3D
	assert_eq(water.get_instance_shader_parameter(&"fall"), 4.5)
	assert_eq(water.get_instance_shader_parameter(&"period"), 2.5)


func test_cave_torches_burn_like_the_torch_in_the_hand() -> void:
	for scene in TORCHES:
		var torch := scene.instantiate()
		_root.add_child(torch)
		assert_false((torch.get_node(^"Model/torch_flame") as Node3D).visible, "old flame hidden")
		var flame := torch.get_node(^"Fire/Flame") as MultiMeshInstance3D
		assert_eq((flame.multimesh.mesh.surface_get_material(0) as ShaderMaterial).shader.resource_path, "res://assets/vfx/live_fire/live_fire.gdshader")
		assert_true((torch.get_node(^"Fire/Embers") as GPUParticles3D).emitting)
		assert_not_null(torch.get_node(^"FlameSway").light, "light still flickers")


func test_daylight_behind_the_exit_goes_out_at_night() -> void:
	var glare := Node3D.new()
	var light := OmniLight3D.new()
	light.light_energy = 4.0
	glare.add_child(light)
	_root.add_child(glare)
	var dark := Area3D.new()
	dark.set_script(DARKNESS)
	dark.glare = glare
	_root.add_child(dark)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	_root.add_child(world)
	dark._world_environment = world
	world.environment.background_energy_multiplier = 1.0
	dark._update_glare()
	assert_almost_eq(light.light_energy, 4.0, 0.01)
	world.environment.background_energy_multiplier = 0.3
	dark._update_glare()
	assert_almost_eq(light.light_energy, 0.0, 0.01)


func test_the_cave_holds_its_new_pieces_and_none_stands_in_gozus_ring() -> void:
	var map := MAP.instantiate()
	var cave := map.get_node(^"Cave")
	for group: String in GROUPS:
		assert_gte(cave.get_node(group).get_child_count(), GROUPS[group], group)
		for piece: Node3D in cave.get_node(group).get_children():
			assert_gt(Vector2(piece.position.x - 300.0, piece.position.z - 200.0).length(), 14.5, "%s stays out of the arena" % piece.name)
	map.free()
