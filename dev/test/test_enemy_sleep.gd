extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")

var _root: Node3D
var _nest: EnemyRespawner
var _enemy: Enemy
var _player: Player


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_root.add_child(floor_body)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 100)
	_root.add_child(_player)
	_nest = EnemyRespawner.new()
	_enemy = AKANAME.instantiate()
	_enemy.position = Vector3(0, 0.05, 0)
	_nest.add_child(_enemy)
	_root.add_child(_nest)
	await wait_physics_frames(3)


func _look() -> void:
	_nest._check_left = 0.0
	await wait_process_frames(2)


func test_far_enemy_sleeps_and_wakes_before_the_player_is_near() -> void:
	assert_true(_enemy.can_process(), "awake at first, so it settles on the ground")
	await _look()
	assert_false(_enemy.can_process(), "asleep at 100 m")
	assert_true(_enemy.is_alive())
	assert_true(_enemy.is_in_group(LockOnComponent.GROUP), "still counts for missions")
	_player.global_position = Vector3(0, 0.05, 60)
	await _look()
	assert_true(_enemy.can_process(), "awake at 60 m")
	assert_gt(EnemyRespawner.SLEEP_DISTANCE, _enemy.aggro_range * 2.0, "awake long before it can notice anyone")


func test_an_enemy_on_the_hunt_stays_awake() -> void:
	_player.global_position = Vector3(0, 0.05, 5)
	assert_true(await wait_until(func() -> bool: return _enemy.state_machine.current_state.name in [&"Chase", &"Attack"], 5.0))
	_enemy.set_physics_process(false)
	_enemy.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = Vector3(0, 0.05, 100)
	await _look()
	assert_true(_enemy.can_process())


func _boss() -> Boss:
	var boss := (load("res://characters/enemies/mezu/mezu.tscn") as PackedScene).instantiate() as Boss
	boss.position = Vector3(20, 0.05, 0)
	_root.add_child(boss)
	await wait_physics_frames(3)
	return boss


func test_a_far_boss_sleeps_and_wakes_before_the_player_is_near() -> void:
	var boss := await _boss()
	assert_true(boss.can_process(), "awake at first, so it settles on the ground")
	boss._check_sleep()
	assert_false(boss.can_process(), "asleep at 100 m")
	assert_true(boss.is_far_asleep())
	_player.global_position = Vector3(20, 0.05, 60)
	_player.settle_camera()
	assert_true(await wait_until(boss.can_process, 1.0), "wakes by itself at 60 m")
	assert_false(boss.is_far_asleep())


func test_a_boss_in_a_fight_or_with_its_music_on_stays_awake() -> void:
	var boss := await _boss()
	boss._music_playing = true
	boss._check_sleep()
	assert_true(boss.can_process(), "its music is still to be stopped")
	boss._music_playing = false
	boss.set_physics_process(false)
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	boss.state_machine.change_state(&"Chase")
	boss._check_sleep()
	assert_true(boss.can_process(), "still fighting")


func test_a_boss_never_falls_asleep_while_the_game_is_paused_but_can_wake() -> void:
	var boss := await _boss()
	get_tree().paused = true
	boss._check_sleep()
	assert_eq(boss.process_mode, Node.PROCESS_MODE_INHERIT)
	get_tree().paused = false
	boss._check_sleep()
	assert_eq(boss.process_mode, Node.PROCESS_MODE_DISABLED)
	get_tree().paused = true
	_player.global_position = Vector3(20, 0.05, 60)
	_player.settle_camera()
	boss._check_sleep()
	get_tree().paused = false
	assert_eq(boss.process_mode, Node.PROCESS_MODE_INHERIT)


func test_a_sleeper_stays_where_it_is() -> void:
	await _look()
	var at := _enemy.global_position
	await wait_physics_frames(30)
	assert_eq(_enemy.global_position, at)
