extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SafeZone := preload("res://characters/enemies/safe_zone.gd")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const BOSS := preload("res://characters/enemies/mezu/mezu.tscn")
const NOTICED := [&"Alert", &"Chase", &"Attack"]

var _root: Node3D
var _player: CharacterBody3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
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


func _add_safe_zone(center: Vector3, size: Vector3) -> void:
	var zone := Area3D.new()
	zone.set_script(SafeZone)
	zone.collision_layer = 0
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	zone.add_child(shape)
	_root.add_child(zone)


func _spawn(scene: PackedScene, at: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	_root.add_child(enemy)
	return enemy


func _state(enemy: Enemy) -> StringName:
	if enemy.state_machine.current_state == null:
		return &""
	return enemy.state_machine.current_state.name


func _wait_state(enemy: Enemy, states: Array, seconds: float) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return _state(enemy) in states, seconds)


func test_notices_player_in_sight() -> void:
	_player.position = Vector3(5, 0, 0)
	var enemy := _spawn(GAKI, Vector3.ZERO)
	assert_true(await _wait_state(enemy, NOTICED, 2.0))


func test_does_not_notice_player_behind_wall() -> void:
	_add_box(Vector3(2.5, 1.5, 0), Vector3(0.3, 3, 6))
	_player.position = Vector3(5, 0, 0)
	var enemy := _spawn(GAKI, Vector3.ZERO)
	await wait_seconds(1.5)
	assert_eq(_state(enemy), &"Idle")


func test_does_not_notice_player_in_safe_zone() -> void:
	_add_safe_zone(Vector3(5, 2, 0), Vector3(4, 6, 4))
	_player.position = Vector3(5, 0, 0)
	var enemy := _spawn(GAKI, Vector3.ZERO)
	await wait_seconds(1.5)
	assert_eq(_state(enemy), &"Idle")


func test_never_walks_into_safe_zone() -> void:
	_add_safe_zone(Vector3(2, 2, 0), Vector3(1, 6, 6))
	_player.position = Vector3(4, 0, 0)
	var enemy := _spawn(GAKI, Vector3.ZERO)
	assert_true(await _wait_state(enemy, NOTICED, 2.0))
	await wait_seconds(3.0)
	assert_gt(enemy.global_position.x, 0.3, "walked toward the zone")
	assert_lt(enemy.global_position.x, 1.5)


func test_gives_up_when_player_reaches_safe_zone() -> void:
	_add_safe_zone(Vector3(7, 2, 0), Vector3(4, 6, 4))
	_player.position = Vector3(4, 0, 0)
	var enemy := _spawn(GAKI, Vector3.ZERO)
	assert_true(await _wait_state(enemy, NOTICED, 2.0))
	_player.position = Vector3(7, 0, 0)
	assert_true(await _wait_state(enemy, [&"Return", &"Idle"], 4.0))
	assert_lt(enemy.global_position.x, 5.0)


func test_jumps_down_a_small_drop() -> void:
	_add_box(Vector3(-4, 1, 0), Vector3(4, 2, 4))
	_player.position = Vector3(1, 0, 0)
	var enemy := _spawn(GAKI, Vector3(-4, 2.1, 0))
	assert_true(await _wait_state(enemy, NOTICED, 2.0))
	await wait_seconds(3.0)
	assert_lt(enemy.global_position.y, 1.0)


func test_stops_at_big_drop() -> void:
	_add_box(Vector3(-4.5, 3.5, 0), Vector3(5, 7, 4))
	_player.position = Vector3(0.5, 0, 0)
	var enemy := _spawn(GAKI, Vector3(-5, 7.1, 0))
	enemy.aggro_range = 20.0
	await wait_physics_frames(5)
	enemy.state_machine.change_state(&"Chase")
	await wait_seconds(3.0)
	assert_gt(enemy.global_position.x, -3.5, "walked toward the edge")
	assert_gt(enemy.global_position.y, 6.0)


func test_returns_home_and_heals_when_pulled_too_far() -> void:
	var enemy := _spawn(GAKI, Vector3.ZERO)
	await wait_physics_frames(5)
	enemy.stats.take_damage(3.0)
	enemy.global_position = Vector3(17, 0, 0)
	_player.position = Vector3(20, 0, 0)
	enemy.state_machine.change_state(&"Chase")
	var home: bool = await Fixtures.wait_for(get_tree(), func() -> bool: return _state(enemy) == &"Idle" and enemy.horizontal_distance_to(Vector3.ZERO) < 1.0, 10.0)
	assert_true(home)
	assert_eq(enemy.stats.current_health, enemy.stats.get_stat(StatNames.MAX_HEALTH))


func test_boss_never_leashes() -> void:
	var boss := _spawn(BOSS, Vector3.ZERO)
	await wait_physics_frames(5)
	boss.global_position = Vector3(30, 0, 0)
	assert_false(boss.can_leash())
	assert_false(boss.is_far_from_home())
