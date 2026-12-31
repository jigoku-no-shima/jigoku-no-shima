extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const DESK := preload("res://assets/summit/enma_desk.tscn")
const SEAT := preload("res://assets/summit/enma_seat.tscn")
const LAVA := preload("res://levels/map/lava.gd")
const POSE := preload("res://characters/player/burn_pose.gd")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const FIGHT := {"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}}
const LEVEL := -1.1
const SHARE := 0.35

var _player: Player
var _enma: EnmaBoss
var _lava: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	Inventory.load_state({})
	Missions.load_state({"active": []})
	_add_box(Vector3(0, -4.5, 0), Vector3(160, 1, 160))
	var disc := _add_box(Vector3(0, -2, 0), Vector3.ONE)
	var round_floor := CylinderShape3D.new()
	round_floor.radius = 15.0
	round_floor.height = 4.0
	(disc.get_child(0) as CollisionShape3D).shape = round_floor
	_lava = Node3D.new()
	_lava.set_script(LAVA)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	(plane.mesh as PlaneMesh).size = Vector2(50, 42)
	plane.position.y = LEVEL
	_lava.add_child(plane)
	_root.add_child(_lava)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 6)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(2, 0.05, 2))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	await wait_seconds(0.3)


func after_each() -> void:
	Input.action_release(&"back")
	Input.action_release(&"forward")
	if is_instance_valid(_root):
		_root.free()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Missions.set_process(true)
	Missions.load_state({"active": []})


func _fight(phase: int) -> void:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 12.6
	cylinder.height = 12.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	_enma = ENMA.instantiate()
	_enma.arena = arena
	_enma.position = Vector3(0, 0, -6.5)
	_enma.rotation.y = PI
	_enma.desk = DESK.instantiate()
	_enma.seat = SEAT.instantiate()
	for wood: Node3D in [_enma.desk, _enma.seat]:
		wood.position = _enma.position
		_root.add_child(wood)
	_root.add_child(_enma)
	Missions.load_state(FIGHT)
	_player.hurtbox.spare(60.0)
	await wait_physics_frames(5)
	for health: float in [_enma.phase_two_health, _enma.phase_three_health].slice(0, phase - 1):
		_enma.stats.current_health = health - 1.0
		_enma.state_machine.change_state(&"Idle")
		_enma.state_machine.change_state(&"Chase")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) == &"Shift", 4.0), "changes")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) != &"Shift", 6.0), "changed")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_enma) not in [&"Idle", &"Alert"], 4.0), "fights")
	assert_eq(_enma.phase, phase)


func _drop(way: float) -> void:
	_player.global_position = Vector3(0, 0.1, -15.7).rotated(Vector3.UP, way)
	assert_true(await wait_until(func() -> bool: return is_instance_valid(_lava._burn), 2.0), "burns")


func _wakes() -> void:
	assert_true(await wait_until(func() -> bool: return not _player.is_talking, 4.0), "can move again")
	await wait_physics_frames(4)
	assert_true(_player.is_on_floor(), "stands on the ground")
	assert_almost_eq(_player.global_position.y, 0.0, 0.05)
	assert_lt(Vector2(_player.global_position.x, _player.global_position.z).length(), 13.9, "not at the edge")
	assert_eq(_burning_parts(), 0, "the flames are out")


func _burning_parts() -> int:
	return _player.find_children("*", "BoneAttachment3D", true, false).filter(func(at: Node) -> bool: return at.get_child_count() > 0 and at.get_child(0).name == &"Flame").size()


func _share_left(falls: int) -> float:
	return _player.stats.get_stat(StatNames.MAX_HEALTH) * (1.0 - SHARE * falls)


func test_burns_loses_a_share_and_wakes_on_safe_ground() -> void:
	await _drop(1.0)
	assert_true(_player.is_talking, "cannot move")
	assert_gt(_burning_parts(), 4)
	await wait_seconds(0.9)
	assert_almost_eq(_player.stats.current_health, _share_left(1), 0.6)
	assert_almost_eq(_player.global_position.y, LEVEL, 0.7, "stays at the surface")
	await _wakes()
	Input.action_press(&"forward")
	var from := _player.global_position
	await wait_seconds(0.6)
	Input.action_release(&"forward")
	assert_gt(_player.global_position.distance_to(from), 0.5, "walks")


func test_wakes_with_his_weapon_on_the_ground(held: StringName = use_parameters([&"naginata", &"axe", &"tanto"])) -> void:
	Inventory.add(held, 1)
	_player.equip(held)
	await wait_seconds(0.5)
	var model := _player.equipment.weapon_grip.get_child(0) as Node3D
	var before := model.transform
	await _drop(1.0)
	assert_true(await wait_until(func() -> bool: return model.top_level, 5.0), "lies beside him")
	await wait_seconds(0.15)
	assert_true(model.top_level)
	assert_lt(absf(model.global_position.y), 0.12, "on the ground")
	assert_lt(absf(model.global_basis.y.normalized().y), 0.05, "flat")
	assert_true(await wait_until(func() -> bool: return not model.top_level, 5.0), "taken up again")
	assert_true(model.transform.is_equal_approx(before), "back in his hand")
	await _wakes()


func test_in_every_phase_the_boss_waits_and_keeps_his_wounds(phase: int = use_parameters([1, 2, 3])) -> void:
	await _fight(phase)
	for way: float in [0.3, 2.4, 4.4]:
		_player.stats.heal(500.0)
		_enma.stats.current_health -= 5.0
		var wounds := _enma.stats.current_health
		await _drop(way)
		await _wakes()
		assert_almost_eq(_player.stats.current_health, _share_left(1), 0.6, "only the lava hurt him")
		assert_gt(_enma.horizontal_distance_to(_player.global_position), 5.5, "not next to the boss")
		await wait_seconds(0.8)
		assert_almost_eq(_player.stats.current_health, _share_left(1), 0.6, "still spared")
		assert_eq(_enma.phase, phase)
		assert_almost_eq(_enma.stats.current_health, wounds, 2.1, "no reset")
		assert_ne(_state(_enma), &"Idle")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_lava._burn), 3.0), "over")
		assert_eq(_enma.state_machine.process_mode, Node.PROCESS_MODE_INHERIT, "fights on")
		_player.hurtbox.spare(60.0)


func test_a_dodge_over_the_edge_and_twice_in_a_row_with_a_full_bag() -> void:
	while Inventory.add(&"stew", 1):
		pass
	var stews := Inventory.count(&"stew")
	_player.global_position = Vector3(0, 0.05, 14.4)
	await wait_physics_frames(3)
	Input.action_press(&"back")
	_player.state_machine.change_state(&"Dodge")
	assert_true(await wait_until(func() -> bool: return is_instance_valid(_lava._burn), 2.0), "falls")
	Input.action_release(&"back")
	await _wakes()
	_player.global_position = Vector3(15.8, 0.1, 0)
	assert_true(await wait_until(func() -> bool: return _player.is_talking, 6.0), "burns again")
	await _wakes()
	assert_almost_eq(_player.stats.current_health, _share_left(2), 0.6)
	assert_eq(Inventory.count(&"stew"), stews)


func test_dies_only_without_health_and_what_he_carried_stays_in_reach() -> void:
	_player.stats.set_current(20.0, 50.0)
	var cube := CarryItem.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3.ONE * 0.4
	cube.add_child(shape)
	_root.add_child(cube)
	assert_true(_player.pick_up(cube))
	await _drop(2.0)
	assert_true(await wait_until(func() -> bool: return not _player.is_alive(), 2.0), "dies")
	assert_false(_player.is_talking)
	assert_true(await wait_until(_player.is_alive, 5.0), "comes back")
	await wait_seconds(0.5)
	assert_almost_eq(_player.global_position.distance_to(Vector3(2, 0, 2)), 0.0, 0.3)
	assert_false(is_instance_valid(_lava._burn))
	assert_gt(cube.global_position.y, -0.1, "not in the lava")
	assert_eq(_burning_parts(), 0)
	assert_eq(_player.get_node(^"Armature/Skeleton3D").get_children().filter(func(pose: Node) -> bool: return pose.get_script() == POSE).size(), 0)


func test_a_scene_waits_until_he_is_out() -> void:
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	await _drop(3.0)
	cutscene.play(Transform3D(Basis(), Vector3(0, 3, 8)), func() -> float: return 0.1, true)
	await wait_seconds(0.5)
	assert_false(cutscene.is_playing())
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0), "plays afterwards")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 12.0), "ends")
	await _wakes()


func test_the_scene_of_a_kill_can_play_over_the_burning() -> void:
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	await _drop(3.0)
	await wait_seconds(0.4)
	cutscene.play_now(func() -> float: return 0.3, func() -> void: pass)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 2.0), "plays at once")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 12.0), "ends")
	await _wakes()
	assert_almost_eq(_player.stats.current_health, _share_left(1), 0.6)


func test_a_game_loaded_in_the_lava_starts_beside_it_unhurt() -> void:
	_lava._trail.clear()
	_player.global_position = Vector3(16.0, LEVEL, 0)
	await wait_seconds(0.5)
	assert_false(is_instance_valid(_lava._burn))
	assert_almost_eq(_player.stats.current_health, _share_left(0), 0.1)
	assert_almost_eq(_player.global_position.y, 0.0, 0.1)
