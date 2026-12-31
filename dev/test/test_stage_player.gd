extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Stage := preload("res://characters/enemies/boss/stage_player.gd")

var _player: Player
var _mezu: MezuBoss
var _cutscene: Cutscene


func before_each() -> void:
	super.before_each()
	Missions.load_state({"active": []})
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 2)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	await wait_until(_player.is_on_floor, 2.0)
	_mezu = await _spawn(MEZU, Vector3.ZERO)
	_cutscene = preload("res://ui/cutscene/cutscene.tscn").instantiate()
	_root.add_child(_cutscene)


func after_each() -> void:
	get_tree().paused = false


func _break_spear() -> void:
	_mezu.begin_phase(2)
	_mezu.stats.current_health = _mezu.phase_three_health - 1.0
	_mezu.state_machine.change_state(&"Chase")


func _until(what: Callable, seconds: float, why: String) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), what, seconds), why)


func _stage() -> Node:
	for child in _player.get_children():
		if child.get_script() == Stage:
			return child
	return null


func test_he_is_gone_for_the_scene_and_back_as_he_was() -> void:
	_player.stats.set_current(60.0, 40.0)
	var worn := _player.equipment.equipped_items().map(func(item: ItemData) -> StringName: return item.id)
	_player.state_machine.change_state(&"Attack")
	_break_spear()
	await _until(func() -> bool: return _mezu.in_scene, 5.0, "filmed")
	assert_false(_player.is_visible_in_tree())
	assert_eq(_player.state_machine.current_state.name, &"Idle")
	assert_gte(_player.global_position.distance_to(_mezu.global_position), Stage.NEAREST)
	assert_false(_player.hurtbox.take_hit(50.0, _mezu.global_position, true))
	assert_eq(_player.stats.current_health, 60.0)
	await _until(_player.is_visible_in_tree, 6.0, "seen again")
	assert_true(_cutscene.is_playing(), "back before the picture is his again")
	var way := (_mezu.global_position - _player.global_position).normalized()
	assert_gt((-_player.armature.global_basis.z).dot(way), 0.99, "he looks at Mezu")
	assert_gt((-_player.spring_arm_pivot.global_basis.z).dot(way), 0.99, "the camera is behind him")
	assert_gt((-_mezu.global_basis.z).dot(-way), 0.99, "Mezu looks at him")
	await _until(func() -> bool: return not get_tree().paused, 3.0, "goes on")
	await wait_physics_frames(2)
	assert_null(_stage())
	_player.hurtbox.take_hit(50.0, _mezu.global_position, true)
	assert_eq(_player.stats.current_health, 60.0, "nothing lands in the first moment")
	assert_eq(_player.equipment.equipped_items().map(func(item: ItemData) -> StringName: return item.id), worn)
	for part: Node in [_player.anim_tree, _player.moves, _player.get_node(^"Armature/Skeleton3D")]:
		assert_eq(part.process_mode, Node.PROCESS_MODE_INHERIT)
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_seconds(Stage.MERCY + 0.2)
	_player.hurtbox.take_hit(5.0, _mezu.global_position, true)
	assert_lt(_player.stats.current_health, 60.0, "not safe for ever")


func test_he_comes_back_when_the_boss_is_gone_or_starts_over(how: String = use_parameters(["boss", "reset"])) -> void:
	_break_spear()
	await _until(func() -> bool: return _mezu.in_scene, 5.0, "filmed")
	assert_false(_player.visible)
	match how:
		"boss":
			_mezu.free()
		"reset":
			_mezu.reset_fight()
	await _until(func() -> bool: return _player.visible, 7.0, "seen again")
	get_tree().paused = false
	await wait_physics_frames(3)
	assert_null(_stage())


func test_a_dying_player_starts_no_scene() -> void:
	_break_spear()
	await _until(func() -> bool: return _state(_mezu) == &"Shift", 2.0, "changes")
	_player.stats.take_damage(1000.0)
	await wait_physics_frames(5)
	assert_eq(_state(_mezu), &"Idle")
	assert_null(Stage.take(_mezu, Vector3.ZERO, 12.0))
	assert_false(_cutscene.is_playing() or _cutscene.is_waiting())
	assert_true(_player.visible)


func test_the_spot_is_free_ground_wherever_the_boss_stands() -> void:
	_add_box(Vector3(3, 0.4, 3), Vector3(1.2, 0.8, 1.2))
	_add_box(Vector3(-4, 1, 1), Vector3(1.2, 2, 1.2))
	_add_box(Vector3(0, 1.5, -5), Vector3(4, 3, 0.6))
	await wait_physics_frames(2)
	var body := _player.get_node(^"CollisionShape3D") as CollisionShape3D
	for out: float in [0.0, 4.0, 8.0, 12.0]:
		for turn in 8:
			_mezu.global_position = Vector3(out, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 8.0 + 0.2)
			await wait_physics_frames(1)
			var spot: Vector3 = Stage.find_spot(_mezu, _player, Vector3.ZERO, 12.0)
			assert_lt(absf(spot.y), 0.1, "on the ground")
			assert_lte(Vector2(spot.x, spot.z).length(), 12.0)
			assert_gte(_mezu.horizontal_distance_to(spot), Stage.NEAREST)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = body.shape
			query.transform.origin = spot + Vector3.UP * 0.55
			query.exclude = [_player.get_rid()]
			assert_eq(_root.get_world_3d().direct_space_state.intersect_shape(query).size(), 0, "nothing in the way")
