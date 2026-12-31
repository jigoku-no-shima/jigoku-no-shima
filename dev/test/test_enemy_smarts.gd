extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const SPEED_UP := 8
const CHASE_SECONDS := 30.0
const RUN_SPEED := 7.5
const WALK_SPEED := 3.0
const MELEE_REACH := 1.4
const LONGEST_WAIT := 6.0

var _root: Node3D
var _player: CharacterBody3D
var _ticks: int
var _steps: int


func before_each() -> void:
	_ticks = Engine.physics_ticks_per_second
	_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = _ticks * SPEED_UP
	Engine.max_physics_steps_per_frame = _steps * SPEED_UP
	Engine.time_scale = SPEED_UP
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3.UP
	_player.add_child(shape)
	_player.add_to_group("player")
	_root.add_child(_player)


func after_each() -> void:
	Engine.physics_ticks_per_second = _ticks
	Engine.max_physics_steps_per_frame = _steps
	Engine.time_scale = 1.0


func _add_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)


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


func _state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * _ticks):
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func _start_chase(enemy: Enemy) -> void:
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")


func _off_angle(enemy: Enemy) -> float:
	var flat := (_player.global_position - enemy.global_position) * Vector3(1.0, 0.0, 1.0)
	return rad_to_deg((-enemy.global_basis.z).angle_to(flat))


func _chase_onibi(label: String, start: Vector3, speed: float) -> void:
	_player.position = start + Vector3(0, 0, 5)
	await _build_paths()
	var onibi := _spawn(start, ONIBI)
	var shots: Array[float] = []
	var clock := [0.0]
	_root.child_entered_tree.connect(func(node: Node) -> void:
		if node is HitboxComponent:
			shots.append(clock[0]))
	await _start_chase(onibi)
	assert_eq(_state(onibi), &"Chase", "the chase started")
	assert_almost_eq(get_physics_process_delta_time(), 1.0 / _ticks, 0.0001, "game steps keep their length")
	var catches := 0
	var held := 0.0
	var moved := 0.0
	var near := false
	for i in int(CHASE_SECONDS * _ticks):
		var before := onibi.global_position
		await get_tree().physics_frame
		clock[0] += 1.0 / _ticks
		var gap := (onibi.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)
		_player.velocity = gap.normalized() * speed if gap.length() > 1.0 else Vector3.ZERO
		_player.move_and_slide()
		moved += before.distance_to(onibi.global_position)
		if gap.length() <= MELEE_REACH:
			held += 1.0 / _ticks
			catches += 0 if near else 1
		near = gap.length() <= MELEE_REACH
	var longest := 0.0
	var last := 0.0
	for at: float in shots + [CHASE_SECONDS]:
		longest = maxf(longest, at - last)
		last = at
	gut.p("%s at %.1f m/s: %d shots at %s, longest wait %.1f s, caught %d times, in reach %.1f s, it walked %.1f m" % [label, speed, shots.size(), shots.map(func(at: float) -> float: return snappedf(at, 0.1)), longest, catches, held, moved])
	assert_gte(shots.size(), 5, "%s: shoots again and again" % label)
	assert_lt(longest, LONGEST_WAIT, "%s: never runs long without a shot" % label)
	assert_gt(catches, 0, "%s: the player catches it" % label)
	assert_gt(held, CHASE_SECONDS / 2.0, "%s: and stays in reach" % label)


func test_chased_onibi_on_open_ground(speed: float = use_parameters([RUN_SPEED, WALK_SPEED])) -> void:
	await _chase_onibi("open ground", Vector3.ZERO, speed)


func test_chased_onibi_by_a_wall(speed: float = use_parameters([RUN_SPEED, WALK_SPEED])) -> void:
	_add_box(Vector3(0, 1.5, -29), Vector3(60, 3, 2))
	await _chase_onibi("wall", Vector3(0, 0, -27), speed)


func test_chased_onibi_in_a_corner(speed: float = use_parameters([RUN_SPEED, WALK_SPEED])) -> void:
	_add_box(Vector3(0, 1.5, -29), Vector3(60, 3, 2))
	_add_box(Vector3(-29, 1.5, 0), Vector3(2, 3, 60))
	await _chase_onibi("corner", Vector3(-27, 0, -27), speed)


func test_cornered_onibi_shoots() -> void:
	_add_box(Vector3(0, 1.5, -1), Vector3(5, 3, 0.5))
	_add_box(Vector3(-1.2, 1.5, 1), Vector3(0.5, 3, 4))
	_add_box(Vector3(1.2, 1.5, 1), Vector3(0.5, 3, 4))
	_player.position = Vector3(0, 0, 2.5)
	await _build_paths()
	var onibi := _spawn(Vector3.ZERO, ONIBI)
	await _start_chase(onibi)
	assert_true(await _until(func() -> bool: return _state(onibi) == &"Attack", 1.0), "shoots at once with nowhere to go")


func test_onibi_slides_along_a_wall() -> void:
	_add_box(Vector3(0, 1.5, -29), Vector3(60, 3, 2))
	_player.position = Vector3(0, 0, -24.5)
	await _build_paths()
	var onibi := _spawn(Vector3(0, 0, -27), ONIBI)
	await _start_chase(onibi)
	assert_true(await _until(func() -> bool: return absf(onibi.global_position.x) > 2.0, 2.0), "moved sideways")


func test_two_gaki_in_line_both_attack() -> void:
	await _build_paths()
	var pack: Array[Enemy] = [_spawn(Vector3(0, 0, 3)), _spawn(Vector3(0, 0, 4.2))]
	await wait_physics_frames(5)
	var struck := {}
	for enemy in pack:
		enemy.state_machine.change_state(&"Chase")
	await _until(func() -> bool:
		for enemy in pack:
			if _state(enemy) == &"Attack":
				struck[enemy] = true
		return struck.size() == 2, 5.0)
	assert_eq(struck.size(), 2, "the one behind walked round")


func test_going_home_turns_on_a_close_player() -> void:
	_player.position = Vector3(6, 0, 0)
	await _build_paths()
	var enemy := _spawn(Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.global_position = Vector3(9, 0, 0)
	enemy.state_machine.change_state(&"Return")
	assert_true(await _until(func() -> bool: return _state(enemy) == &"Attack", 2.0), "turned back")


func test_turns_to_the_player_before_a_swing() -> void:
	_player.position = Vector3(0, 0, 1.2)
	var enemy := _spawn(Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.global_position = Vector3.ZERO
	enemy.rotation.y = 0.0
	assert_lt(enemy.distance_to_player(), enemy.attack_range, "in reach")
	assert_gt(_off_angle(enemy), 170.0, "the player is behind it")
	enemy.state_machine.change_state(&"Chase")
	assert_true(await _until(func() -> bool: return _state(enemy) == &"Attack", 2.0), "attacked")
	assert_lt(_off_angle(enemy), 31.0, "faces the player when the swing starts")


func test_turns_to_the_player_after_a_swing() -> void:
	_player.position = Vector3(0, 0, -1.2)
	var enemy := _spawn(Vector3.ZERO)
	await _start_chase(enemy)
	assert_true(await _until(func() -> bool: return _state(enemy) == &"Attack", 1.0), "attacked")
	_player.global_position = enemy.global_position + enemy.global_basis.z * 1.2
	assert_gt(_off_angle(enemy), 170.0, "the player stepped behind it")
	assert_true(await _until(func() -> bool: return _state(enemy) == &"Chase", 2.0), "the swing ended")
	assert_true(await _until(func() -> bool: return _off_angle(enemy) < 30.0, 1.0), "turned round")
