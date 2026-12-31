extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const LAVA := preload("res://levels/map/lava.gd")
const ARMOR := &"samurai_armor"

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)


func after_each() -> void:
	for action: StringName in [&"forward", &"run", &"block", &"right"]:
		Input.action_release(action)
	Inventory.load_state({})


func _box(center: Vector3, size: Vector3, tilt := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = center
	body.rotation.x = deg_to_rad(tilt)
	_root.add_child(body)
	return body


func _enter(at := Vector3(0, 0.05, 0)) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	_root.add_child(_player)
	await wait_physics_frames(20)


func _state() -> StringName:
	return _player.state_machine.current_state.name


func test_a_jump_up_a_slope_ends_on_the_slope(tilt: float = use_parameters([20.0, 30.0, 35.0, 40.0, 44.0])) -> void:
	_box(Vector3.ZERO, Vector3(20, 1, 120), tilt)
	await _enter(Vector3(0, 1.5, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0))
	_player.stats.stamina_regen_per_second = 500.0
	Input.action_press(&"forward")
	Input.action_press(&"run")
	_player.run_toggled = true
	await wait_seconds(0.8)
	_player.state_machine.change_state(&"Jump")
	var stuck := 0
	for i in 90:
		await wait_physics_frames(1)
		if _state() in [&"Jump", &"Fall"] and _player.is_on_floor():
			stuck += 1
	assert_lt(stuck, 3, "in the air pose on the ground")
	assert_true(_state() in [&"Run", &"Walk"], String(_state()))


func test_new_armor_keeps_the_share_of_health_both_ways() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	Inventory.add(ARMOR, 1)
	var stats := _player.stats
	stats.set_current(50.0, 100.0)
	Fixtures.equip(_player, ARMOR)
	var most := stats.get_stat(StatNames.MAX_HEALTH)
	assert_gt(most, 100.0)
	assert_almost_eq(stats.current_health, most / 2.0, 0.001)
	for i in 21:
		Fixtures.equip(_player, ARMOR)
	assert_almost_eq(stats.current_health, 50.0, 0.001, "changing gear heals nothing")
	stats.set_current(100.0, 100.0)
	Fixtures.equip(_player, ARMOR)
	assert_eq(stats.current_health, most, "full stays full")
	stats.set_current(most * 0.5, 100.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_player.save_state()))
	_player.equipment.unequip_all()
	stats.set_current(10.0, 100.0)
	_player.load_state(saved)
	assert_almost_eq(stats.current_health, most * 0.5, 0.001, "as saved")
	Fixtures.equip(_player, ARMOR)
	assert_almost_eq(stats.current_health, 50.0, 0.001, "right after a load too")


func test_health_comes_back_to_half_after_a_while() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	var stats := _player.stats
	stats.take_damage(53.0)
	await wait_seconds(0.5)
	assert_almost_eq(stats.current_health, 47.0, 0.001, "not yet")
	stats._unhurt_for = stats.health_regen_delay
	await wait_seconds(0.5)
	assert_true(stats.is_mending())
	assert_between(stats.current_health, 47.5, 48.6)
	await wait_seconds(1.6)
	assert_almost_eq(stats.current_health, 50.0, 0.001, "only to half")
	assert_false(stats.is_mending())
	stats.take_damage(1.0)
	await wait_seconds(0.3)
	assert_almost_eq(stats.current_health, 49.0, 0.001, "a hit starts the wait again")


func test_a_block_and_a_perfect_block_differ_and_hold_on() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	var gaki: Enemy = GAKI.instantiate()
	gaki.position = Vector3(0, 0.05, -1.4)
	_root.add_child(gaki)
	await wait_physics_frames(3)
	Inventory.add(&"shield", 1)
	Fixtures.equip(_player, &"shield")
	Input.action_press(&"block")
	_player.state_machine.change_state(&"Block")
	await wait_physics_frames(2)
	assert_true(_player.hurtbox.take_hit(10.0, gaki.global_position), "perfect")
	gaki._on_hit_parried(_player.hurtbox)
	assert_true(_player.is_hit_stopped())
	assert_eq(_player._sfx[&"perfect_block"].stream, _player.guard.perfect_sound)
	assert_false(_player._sfx.has(&"block"))
	assert_eq(gaki.state_machine.current_state.name, &"Stunned")
	await wait_seconds(0.5)
	assert_false(_player.is_hit_stopped())
	assert_eq(gaki.state_machine.process_mode, Node.PROCESS_MODE_INHERIT)
	var from := _player.global_position
	assert_false(_player.hurtbox.take_hit(10.0, gaki.global_position), "late")
	assert_ne(_player._sfx[&"block"].stream, _player.guard.perfect_sound)
	await wait_seconds(0.4)
	assert_eq(_state(), &"Block")
	assert_between(_player.global_position.z - from.z, 0.1, 0.5, "pushed back a little")


func test_bare_arms_block_with_their_own_sound() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	Input.action_press(&"block")
	_player.state_machine.change_state(&"Block")
	await wait_physics_frames(2)
	_player.hurtbox.take_hit(10.0, _player.global_position + Vector3.FORWARD)
	assert_eq(_player._sfx[&"block"].stream, _player.guard.arms_sound)
	assert_null(_player._hurt_audio, "no hurt sound behind the guard")


func test_a_high_fall_lands_harder_than_a_hop() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	_player.state_machine.change_state(&"Jump")
	await wait_seconds(1.2)
	var hop := _player._sfx[&"land"].volume_db
	assert_eq(_player._sfx[&"land"].stream, _player.land_stone_sound)
	assert_false(_player._sfx.has(&"land_heavy"))
	_player.global_position = Vector3(0, 0.9, 0)
	await wait_physics_frames(2)
	for i in 5:
		_player.global_position.y += 0.8
		_player.velocity = Vector3.ZERO
		await wait_physics_frames(1)
	await wait_seconds(1.5)
	assert_gt(_player._sfx[&"land"].volume_db, hop + 3.0)
	assert_true(_player._sfx.has(&"land_heavy"))


func test_lava_never_returns_him_to_a_lone_rock() -> void:
	_box(Vector3(0, -4.5, 0), Vector3(80, 1, 80))
	_box(Vector3(0, -1, 25), Vector3(40, 2, 20))
	_box(Vector3(0, -1, 11), Vector3(5, 2, 5))
	var lava := Node3D.new()
	lava.set_script(LAVA)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	(plane.mesh as PlaneMesh).size = Vector2(60, 60)
	plane.position.y = -1.1
	lava.add_child(plane)
	_root.add_child(lava)
	await _enter(Vector3(0, 0.05, 18))
	await wait_seconds(0.4)
	_player.global_position = Vector3(0, 0.05, 11)
	await wait_seconds(0.6)
	assert_gt(lava._trail.size(), 1, "he stood on the rock too")
	var spot: Vector3 = lava.safe_spot(Vector3(0, -1.0, 7), null)
	assert_between(spot.z, 17.0, 25.0, "back on the shore")
	assert_gt((lava.way_out(spot) as Vector3).z, 0.7, "the lava is behind him")


func test_both_hands_stay_on_the_mallet_in_the_block_and_on_the_way_there() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _enter()
	Inventory.add(&"wooden_mallet", 1)
	Fixtures.equip(_player, &"wooden_mallet")
	await wait_seconds(0.4)
	assert_lt(await _farthest_fist(5), 0.01, "rest")
	Input.action_press(&"block")
	_player.state_machine.change_state(&"Block")
	assert_lt(await _farthest_fist(20), 0.05, "on the way")
	assert_true(_player.is_blocking)
	assert_lt(await _farthest_fist(5), 0.01, "block")


func _farthest_fist(frames: int) -> float:
	var bones := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	var most := 0.0
	for i in frames:
		await bones.skeleton_updated
		var shaft := _player.equipment.weapon_model().global_transform
		for side: String in ["lowerarm.l", "lowerarm.r"]:
			var fist := bones.global_transform * bones.get_bone_global_pose(bones.find_bone(side)) * Vector3(0.0, 0.19, 0.0)
			most = maxf(most, (fist - shaft.origin).slide(shaft.basis.y.normalized()).length())
	return most
