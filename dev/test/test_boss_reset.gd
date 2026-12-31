extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const ENMA := preload("res://characters/enemies/enma/enma.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const FIGHTING := [&"Alert", &"Chase", &"Attack", &"Charge"]
const FAR_AWAY := Vector3(-60, 0.05, 0)
const SPAWN_YAW := -2.0

var _root: Node3D
var _balance: int


func before_all() -> void:
	_balance = Money.balance


func after_all() -> void:
	Money.set_balance(_balance)


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(160, 1, 160))


func _add_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)


func _add_arena(size: Vector3) -> Area3D:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	arena.add_child(shape)
	_root.add_child(arena)
	return arena


func _stub_player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3.UP
	player.add_child(shape)
	player.add_to_group("player")
	player.position = at
	_root.add_child(player)
	return player


func _real_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	_root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	player.set_checkpoint(FAR_AWAY)
	assert_true(await wait_until(player.is_on_floor, 2.0), "player landed")
	return player


func _spawn_boss(scene: PackedScene, at: Vector3, arena: Area3D) -> Boss:
	var boss: Boss = scene.instantiate()
	boss.position = at
	boss.rotation.y = SPAWN_YAW
	boss.arena = arena
	_root.add_child(boss)
	await wait_physics_frames(5)
	return boss


func _spawn_at(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, SPAWN_YAW), at)


func _state(machine: StateMachine) -> StringName:
	return machine.current_state.name if machine.current_state != null else &""


func _kill(player: Player) -> void:
	player.stats.take_damage(player.stats.get_stat(StatNames.MAX_HEALTH))
	assert_eq(_state(player.state_machine), &"Dead")


func _wait_respawn(player: Player) -> void:
	var back := func() -> bool: return _state(player.state_machine) != &"Dead"
	assert_true(await Fixtures.wait_for(get_tree(), back, player.death_linger + 1.0), "respawned")
	await wait_physics_frames(3)


func _assert_reset(boss: Boss, spawn: Transform3D) -> void:
	assert_lt(boss.global_position.distance_to(spawn.origin), 0.1, "back at spawn")
	assert_gt(boss.global_basis.z.dot(spawn.basis.z), 0.999, "facing as spawned")
	assert_eq(boss.stats.current_health, boss.stats.get_stat(StatNames.MAX_HEALTH))
	assert_eq(_state(boss.state_machine), &"Idle")


func test_fighting_boss_resets_when_player_respawns() -> void:
	var arena := _add_arena(Vector3(20, 6, 20))
	var player := await _real_player()
	var boss := await _spawn_boss(MEZU, Vector3(6, 0, 0), arena)
	var spawn := _spawn_at(Vector3(6, 0, 0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(boss.state_machine) in FIGHTING, 3.0), "fighting")
	boss.global_position = Vector3(3, 0, 5)
	boss.stats.take_damage(boss.stats.get_stat(StatNames.MAX_HEALTH) / 2.0)
	await wait_physics_frames(2)
	assert_gt(boss.global_position.distance_to(spawn.origin), 1.0, "moved off spawn")
	_kill(player)
	await _wait_respawn(player)
	_assert_reset(boss, spawn)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not boss.holds_player(), 0.5), "fight over, so no bar or music")
	await wait_seconds(0.5)
	assert_false(boss.holds_player(), "stays over")


func test_each_boss_resets_when_player_respawns(scene: PackedScene = use_parameters([MEZU, GOZU, CEDAR, ENMA])) -> void:
	var player := await _real_player()
	var boss := await _spawn_boss(scene, Vector3(50, 0, 0), null)
	var spawn := _spawn_at(Vector3(50, 0, 0))
	boss.global_position = Vector3(45, 0, 4)
	boss.rotation.y = 1.0
	boss.stats.take_damage(boss.stats.get_stat(StatNames.MAX_HEALTH) / 2.0)
	await wait_physics_frames(2)
	assert_gt(boss.global_position.distance_to(spawn.origin), 1.0, "moved off spawn")
	_kill(player)
	await _wait_respawn(player)
	_assert_reset(boss, spawn)


func test_boss_resets_once_player_leaves_arena_past_grace() -> void:
	var arena := _add_arena(Vector3(20, 6, 20))
	var player := _stub_player(Vector3.ZERO)
	var boss: ArenaBoss = await _spawn_boss(MEZU, Vector3(6, 0, 0), arena)
	boss.leave_grace = 0.5
	var spawn := _spawn_at(Vector3(6, 0, 0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(boss.state_machine) in FIGHTING, 3.0), "fighting")
	boss.global_position = Vector3(3, 0, 5)
	boss.stats.take_damage(boss.stats.get_stat(StatNames.MAX_HEALTH) / 2.0)
	player.global_position = FAR_AWAY
	await wait_physics_frames(2)
	assert_gt(boss.global_position.distance_to(spawn.origin), 1.0, "waits out the grace first")
	var home := func() -> bool: return _state(boss.state_machine) == &"Idle" and boss.global_position.distance_to(spawn.origin) < 0.1
	assert_true(await Fixtures.wait_for(get_tree(), home, 3.0), "reset")
	_assert_reset(boss, spawn)
	assert_false(boss.holds_player())


func test_player_against_the_wall_stays_in_the_fight(scene: PackedScene = use_parameters([MEZU, GOZU, CEDAR, ENMA])) -> void:
	var arena := _add_arena(Vector3(20, 6, 20))
	var player := _stub_player(Vector3(0, 0, 10.3))
	var boss := await _spawn_boss(scene, Vector3(6, 0, 0), arena)
	assert_eq(_state(boss.state_machine), &"Idle")
	assert_false(boss.player_in_arena(), "no fight yet: the edge is exact")
	boss.state_machine.change_state(&"Chase")
	assert_eq(_state(boss.state_machine), &"Chase")
	assert_true(boss.player_in_arena(), "fighting: a player at the wall is still in")
	player.global_position.z = 10.7
	assert_false(boss.player_in_arena(), "well past the wall is out")


func test_cedar_waits_out_grace_before_reset() -> void:
	var arena := _add_arena(Vector3(20, 6, 20))
	var player := _stub_player(Vector3.ZERO)
	var boss := await _spawn_boss(CEDAR, Vector3(6, 0, 0), arena)
	boss.leave_grace = 1.0
	var spawn := _spawn_at(Vector3(6, 0, 0))
	boss.state_machine.change_state(&"Chase")
	await wait_physics_frames(2)
	assert_eq(_state(boss.state_machine), &"Chase")
	boss.global_position = Vector3(3, 0, 5)
	boss.stats.take_damage(boss.stats.get_stat(StatNames.MAX_HEALTH) / 2.0)
	player.global_position = Vector3(-12, 0, 0)
	await wait_seconds(0.5)
	assert_ne(_state(boss.state_machine), &"Idle", "still fighting inside the grace")
	assert_lt(boss.stats.current_health, boss.stats.get_stat(StatNames.MAX_HEALTH))
	assert_gt(boss.global_position.distance_to(spawn.origin), 1.0)
	var home := func() -> bool: return _state(boss.state_machine) == &"Idle" and boss.global_position.distance_to(spawn.origin) < 0.1
	assert_true(await Fixtures.wait_for(get_tree(), home, 2.0), "reset past the grace")
	_assert_reset(boss, spawn)


func test_enemy_return_timeout_ends_at_home() -> void:
	_add_box(Vector3(3, 1.5, 0), Vector3(0.5, 3, 10))
	var enemy: Enemy = GAKI.instantiate()
	_root.add_child(enemy)
	await wait_physics_frames(5)
	var home := enemy.home_position
	enemy.return_timeout = 0.5
	enemy.global_position = Vector3(6, 0, 0)
	enemy.state_machine.change_state(&"Return")
	await wait_seconds(0.3)
	assert_eq(_state(enemy.state_machine), &"Return")
	assert_gt(enemy.global_position.x, 3.0, "blocked by the wall")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(enemy.state_machine) == &"Idle", 2.0), "gave up walking")
	assert_lt(enemy.horizontal_distance_to(home), 0.5)
	assert_eq(enemy.home_position, home)


func test_death_costs_quarter_of_coins(case: Array = use_parameters([[100, 75], [7, 6], [1, 1], [0, 0]])) -> void:
	var player := await _real_player()
	Money.set_balance(case[0])
	_kill(player)
	assert_eq(Money.balance, case[1])
