extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SafeZone := preload("res://characters/enemies/safe_zone.gd")
const MAP := preload("res://levels/map/map.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const FENCE := preload("res://assets/village/farm_fence.tscn")

var _root: Node3D
var _player: CharacterBody3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	_player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3.UP
	_player.add_child(shape)
	_player.add_to_group("player")
	_root.add_child(_player)


func _add_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)


func _add_fence(center: Vector3, turned: bool) -> void:
	var fence: Node3D = FENCE.instantiate()
	fence.position = center
	fence.rotation.y = PI / 2.0 if turned else 0.0
	_root.add_child(fence)


func _build_paths() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_height = 2.0
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, _root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	_root.add_child(region)
	var world := _root.get_world_3d().navigation_map
	var loaded: bool = await Fixtures.wait_for(get_tree(), func() -> bool: return not NavigationServer3D.map_get_path(world, Vector3(0, 0, 9), Vector3(1, 0, 9), true).is_empty(), 5.0)
	assert_true(loaded, "the paths loaded")


func _spawn(at: Vector3, scene: PackedScene = GAKI) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	enemy.aggro_range = 20.0
	_root.add_child(enemy)
	return enemy


func _wait_state(enemy: Enemy, state: StringName, seconds: float) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return enemy.state_machine.current_state.name == state, seconds)


func test_chases_around_a_corner_trap() -> void:
	_add_box(Vector3(2, 1.5, 0), Vector3(0.5, 3, 6))
	_add_box(Vector3(0, 1.5, 3), Vector3(4, 3, 0.5))
	_player.position = Vector3(4, 0, 0)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")
	assert_true(await _wait_state(enemy, &"Attack", 6.0), "reached the player")


func test_chases_around_fences() -> void:
	for z: float in [-2.64, 0.0, 2.64]:
		_add_fence(Vector3(2, 0, z), true)
	_add_fence(Vector3(0.68, 0, 3.96), false)
	_add_fence(Vector3(0.68, 0, -3.96), false)
	_player.position = Vector3(4, 0, 0)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")
	assert_true(await _wait_state(enemy, &"Attack", 8.0), "reached the player")
	assert_gt(enemy.global_position.x, 2.0, "on the player's side of the fence")


func test_walks_home_around_a_wall() -> void:
	_add_box(Vector3(2, 1.5, 0), Vector3(0.5, 3, 6))
	_player.position = Vector3(-14, 0, -14)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO)
	enemy.aggro_range = 1.0
	await wait_physics_frames(5)
	enemy.global_position = Vector3(4, 0, 0)
	enemy.state_machine.change_state(&"Return")
	assert_true(await _wait_state(enemy, &"Idle", 8.0), "home before the teleport at 10 s")
	assert_lt(enemy.horizontal_distance_to(Vector3.ZERO), 1.0)


func test_waits_calmly_below_a_player_it_cannot_reach() -> void:
	_add_box(Vector3(4, 1.25, 0), Vector3(3, 2.5, 3))
	_player.position = Vector3(4, 2.5, 0)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")
	await wait_seconds(2.5)
	var spot := enemy.global_position
	assert_eq(enemy.anim_player.current_animation, "idle")
	await wait_seconds(1.0)
	assert_lt(enemy.global_position.distance_to(spot), 0.05, "stands still")
	assert_eq(enemy.state_machine.current_state.name, &"Chase")


func test_onibi_close_behind_a_wall_finds_a_shot() -> void:
	_add_box(Vector3(2, 1.5, 0), Vector3(0.5, 3, 6))
	_player.position = Vector3(4, 0, 0)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO, ONIBI)
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")
	assert_true(await _wait_state(enemy, &"Attack", 8.0), "came round to shoot")


func test_bosses_keep_their_own_chase() -> void:
	var regular: Script = _spawn(Vector3.ZERO).state_machine.get_node(^"Chase").get_script()
	for path: String in ["cedar/cedar", "gozu/gozu", "mezu/mezu", "enma/enma"]:
		var boss: Boss = load("res://characters/enemies/%s.tscn" % path).instantiate()
		assert_ne(boss.get_node(^"StateMachine/Chase").get_script(), regular, path)
		assert_false(boss.can_leash(), "%s never walks home" % path)
		assert_eq(boss.waypoints.size(), 0, "%s never patrols" % path)
		boss.free()


func test_map_paths_are_up_to_date() -> void:
	var map: Node3D = MAP.instantiate()
	for node in map.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and not script.is_tool() and script != SafeZone:
			node.set_script(null)
	add_child_autofree(map)
	var paths := map.get_node(^"EnemyPaths")
	assert_false(paths.is_stale(), "select EnemyPaths in map.tscn, press Rebuild Enemy Paths, save")
	var world := map.get_world_3d().navigation_map
	var off := func(spot: Vector3) -> float: return NavigationServer3D.map_get_closest_point(world, spot).distance_to(spot)
	var samishi: Node3D = map.get_node(^"Enemies/Samishi/Samishi1")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return off.call(samishi.global_position) < 1.0, 10.0), "the paths loaded")
	for kind in map.get_node(^"Enemies").get_children():
		for enemy: Node3D in kind.get_children():
			assert_lt(off.call(enemy.global_position), 1.0, "%s stands on the paths" % enemy.name)
