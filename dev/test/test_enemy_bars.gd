extends GutTest

const BARS_SCENE := preload("res://ui/enemy_bars/enemy_bars.tscn")
const BARS := preload("res://ui/enemy_bars/enemy_bars.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const BOSS := preload("res://characters/enemies/mezu/mezu.tscn")
const ROOM_CENTER := Vector3(30, 1, 0)

var _root: Node3D
var _player: Player
var _gaki: Enemy
var _boss: Boss
var _bars: Node


func before_each() -> void:
	await wait_physics_frames(2)
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)


func after_all() -> void:
	Inventory.load_state({})


func _add_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)
	return body


func _add_room() -> void:
	var room := Area3D.new()
	room.name = "BossTriggerRoom"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 4, 10)
	shape.shape = box
	room.add_child(shape)
	room.position = ROOM_CENTER
	_root.add_child(room)


func _spawn(scene: PackedScene, at: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	_root.add_child(enemy)
	enemy.aggro_range = 0.0
	return enemy


func _start(gaki_at: Vector3) -> void:
	_add_room()
	_gaki = _spawn(GAKI, gaki_at)
	_boss = _spawn(BOSS, ROOM_CENTER + Vector3(0, -0.95, 3))
	_bars = BARS_SCENE.instantiate()
	_root.add_child(_bars)
	await wait_physics_frames(5)


func _press_lock_on() -> void:
	var press := InputEventAction.new()
	press.action = &"lock_on"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	var release := InputEventAction.new()
	release.action = &"lock_on"
	Input.parse_input_event(release)
	await wait_physics_frames(2)


func test_no_bar_before_a_hit() -> void:
	await _start(Vector3(0, 0, -4))
	assert_false(_bars.shows_bar_for(_gaki))


func test_hit_shows_bar_then_it_fades() -> void:
	await _start(Vector3(0, 0, -4))
	_gaki.stats.take_damage(1.0)
	await wait_physics_frames(2)
	assert_true(_bars.shows_bar_for(_gaki))
	await wait_seconds(BARS.SHOW_TIME + 0.3)
	assert_false(_bars.shows_bar_for(_gaki))


func test_lock_on_shows_bar_without_a_hit() -> void:
	await _start(Vector3(0, 0, -4))
	await _press_lock_on()
	assert_eq(_player.lock_on.target, _gaki)
	assert_true(_bars.shows_bar_for(_gaki))


func test_wall_hides_bar() -> void:
	_add_box(Vector3(0, 2, -2), Vector3(4, 4, 0.3))
	await _start(Vector3(0, 0, -4))
	_gaki.stats.take_damage(1.0)
	await wait_physics_frames(2)
	assert_false(_bars.shows_bar_for(_gaki))


func test_enemy_behind_camera_has_no_bar() -> void:
	await _start(Vector3(0, 0, 9))
	_gaki.stats.take_damage(1.0)
	await wait_physics_frames(2)
	assert_false(_bars.shows_bar_for(_gaki))


func test_freed_enemy_drops_out() -> void:
	await _start(Vector3(0, 0, -4))
	_gaki.stats.take_damage(1.0)
	await wait_physics_frames(2)
	_gaki.queue_free()
	await wait_physics_frames(3)
	assert_eq(_bars._tracks.size(), 1, "only the boss left")


func test_boss_gets_no_floating_bar() -> void:
	await _start(Vector3(0, 0, -4))
	_boss.stats.take_damage(1.0)
	await wait_physics_frames(2)
	assert_false(_bars.shows_bar_for(_boss))


func test_boss_bar_shows_only_in_boss_room() -> void:
	await _start(Vector3(0, 0, -4))
	assert_false(_bars.shows_boss_bar())
	_player.global_position = ROOM_CENTER + Vector3(0, -0.95, -2)
	await wait_physics_frames(5)
	assert_true(_bars.shows_boss_bar())
	_player.global_position = Vector3(0, 0.05, 0)
	await wait_physics_frames(5)
	assert_false(_bars.shows_boss_bar())


func test_boss_bar_goes_once_boss_is_gone() -> void:
	await _start(Vector3(0, 0, -4))
	_player.global_position = ROOM_CENTER + Vector3(0, -0.95, -2)
	await wait_physics_frames(5)
	assert_true(_bars.shows_boss_bar())
	_boss.queue_free()
	await wait_physics_frames(3)
	assert_false(_bars.shows_boss_bar())


func test_chip_waits_then_drains_to_health() -> void:
	var track = BARS.Track.new()
	track.hit(1.0)
	track.tick(0.5, BARS.CHIP_DELAY - 0.1)
	assert_eq(track.chip, 1.0, "holds during the delay")
	track.tick(0.5, 0.2)
	assert_lt(track.chip, 1.0, "drains after the delay")
	assert_gt(track.chip, 0.5)
	track.tick(0.5, 1.0)
	assert_eq(track.chip, 0.5)


func test_second_hit_keeps_older_chip() -> void:
	var track = BARS.Track.new()
	track.hit(1.0)
	track.tick(0.6, 0.1)
	track.hit(0.6)
	assert_eq(track.chip, 1.0)
