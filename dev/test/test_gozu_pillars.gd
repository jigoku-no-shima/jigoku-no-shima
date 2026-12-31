extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CAGE := preload("res://assets/cave/gozu_cage.tscn")
const PILLAR := preload("res://assets/cave/gozu_pillar.tscn")
const Flail := preload("res://characters/enemies/gozu/gozu_flail.gd")
const QUAKE := preload("res://characters/enemies/gozu/gozu_quake.tres")

var _player: Player
var _gozu: GozuBoss
var _pillar: Node3D


func _start(pillar_at: Vector3) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, -4)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	_gozu = GOZU.instantiate()
	for spot: Vector3 in [Vector3(9, 3.1, 9), Vector3(-9, 3.1, 9)]:
		var cage: Node3D = CAGE.instantiate()
		cage.position = spot
		_root.add_child(cage)
		_gozu.cages.append(cage)
	_pillar = PILLAR.instantiate()
	_pillar.position = pillar_at
	_root.add_child(_pillar)
	_gozu.pillars.append(_pillar)
	_root.add_child(_gozu)
	await wait_physics_frames(5)
	_player.stats.set_current(100.0, 100.0)
	_gozu.state_machine.change_state(&"Idle")


func _strike(attack: BossAttack) -> void:
	_gozu.state_machine.change_state(&"Idle")
	_gozu.global_position = Vector3(0, 0.05, 0)
	_gozu.rotation = Vector3.ZERO
	_gozu.use_attack(attack)
	_gozu.state_machine.change_state(&"Attack")


func _over() -> bool:
	return _state(_gozu) != &"Attack"


func _named(anim: StringName) -> BossAttack:
	return (_gozu._first_attacks + _gozu.second_attacks + _gozu.third_attacks).filter(func(attack: BossAttack) -> bool: return attack.anim == anim)[0]


func test_a_pillar_stops_his_blows_and_the_hero_s(stands: bool = use_parameters([true, false])) -> void:
	await _start(Vector3(0, 0, -1.15))
	if not stands:
		_pillar.shatter(Vector3.FORWARD)
	for anim: StringName in [&"attackScratch", &"sweep", &"gore"]:
		_player.stats.set_current(100.0, 100.0)
		_player.global_position = Vector3(0, 0.05, -2.1)
		_strike(_named(anim))
		assert_true(await Fixtures.wait_for(get_tree(), _over, 5.0))
		assert_eq(_player.stats.current_health == 100.0, stands, anim)
	_player.global_position = Vector3(0, 0.05, -2.1)
	await wait_physics_frames(3)
	assert_eq(_gozu.hurtbox.ignores_hits, stands)


func test_who_comes_out_from_behind_it_is_hit() -> void:
	await _start(Vector3(0, 0, -1.15))
	_player.global_position = Vector3(0, 0.05, -2.1)
	var blow := _named(&"sweep")
	_strike(blow)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu.hitbox.monitoring, 3.0))
	await wait_physics_frames(3)
	assert_eq(_player.stats.current_health, 100.0)
	_player.global_position = Vector3(1.6, 0.05, -1.2)
	await wait_physics_frames(6)
	assert_lt(_player.stats.current_health, 100.0)


func test_hiding_makes_the_ground_burst() -> void:
	await _start(Vector3(0, 0, -2.9))
	_player.global_position = Vector3(0, 0.05, -3.85)
	_gozu.rotation = Vector3.ZERO
	_gozu._hidden_for = GozuBoss.PATIENCE
	assert_eq(_gozu.available_attacks(), [QUAKE] as Array[BossAttack])
	_strike(QUAKE)
	assert_almost_eq(_gozu.current_attack.center_ahead, 2.9, 0.1)
	assert_true(await Fixtures.wait_for(get_tree(), _over, 5.0))
	assert_lt(_player.stats.current_health, 100.0, "reaches round the pillar")
	assert_lt(_gozu._hidden_for, GozuBoss.PATIENCE, "not twice in a row")


func test_he_makes_room_when_he_stands_too_close_to_the_pillar() -> void:
	await _start(Vector3(0, 0, -1.6))
	_player.global_position = Vector3(0, 0.05, -3.2)
	_gozu.rotation = Vector3.ZERO
	_gozu._hidden_for = GozuBoss.PATIENCE * 2.0
	_gozu.state_machine.change_state(&"Chase")
	assert_true(_gozu.needs_room_to_pound())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gozu._quakes(), 5.0), "backs off and pounds")


func test_the_cage_never_goes_through_a_pillar(at: Vector3 = use_parameters([Vector3(-0.6, 0, -3.2), Vector3(0.4, 0, -3.4), Vector3(-1.4, 0, -4.5), Vector3(0.1, 0, -5.4)])) -> void:
	await _start(at)
	_gozu.enter_phase(2)
	_gozu.grip_cage(null)
	_gozu.flail.tear()
	_gozu.flail.take()
	_gozu.flail.at = Vector3(-1.5, 0.5, 0.2)
	_gozu.flail._waiting = false
	_player.hurtbox.monitorable = false
	for anim: StringName in [&"cast", &"whirl", &"heave"]:
		_player.global_position = Vector3(0, 0.05, -5.8 if anim == &"cast" else -3.0)
		if anim == &"whirl" and _gozu._whirl_room() < GozuBoss.WHIRL_LEAST:
			continue
		var flail: Node3D = _gozu.flail
		_strike(_named(anim))
		var nearest := INF
		var chain := INF
		var fastest := 0.0
		var was: Vector3 = flail.at
		var until := Time.get_ticks_msec() + 4800
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			nearest = minf(nearest, GozuBoss.horizontal_distance_between(flail.at, at) if flail.at.y < Flail.PILLAR_TOP else INF)
			if flail.stage == Flail.Stage.HELD:
				var way: PackedVector3Array = flail._way_round(_gozu.left_palm(), flail._ring())
				for k in way.size() - 1:
					var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(way[k].x, way[k].z), Vector2(way[k + 1].x, way[k + 1].z))
					chain = minf(chain, near.distance_to(Vector2(at.x, at.z)))
			fastest = maxf(fastest, flail.at.distance_to(was))
			was = flail.at
		gut.p("%s %s cage %.2f chain %.2f step %.2f" % [at, anim, nearest, chain, fastest])
		assert_gt(nearest, 0.9, "%s: cage beside the pillar" % anim)
		assert_gt(chain, 0.4, "%s: chain round the pillar" % anim)
		assert_lt(_gozu.left_palm().distance_to(flail._ring()), Flail.ROPE + 1.2, "%s: back with him" % anim)


func test_the_burning_crack_is_gone_after_a_reset() -> void:
	await _start(Vector3(9, 0, 0))
	_gozu.enter_phase(3)
	_player.global_position = Vector3(0, 0.05, -2.0)
	_strike(_named(&"attackUpperpunch"))
	assert_not_null(_gozu._fire_line)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _gozu._burns.is_empty(), 3.0), "burns")
	await wait_seconds(0.4)
	assert_true(_gozu._burns[-1].holds(Vector3(0, 0.05, -4.0)), "ahead of him")
	_gozu.reset_fight()
	await wait_physics_frames(3)
	assert_eq(_root.get_children().filter(func(node: Node) -> bool: return node is GozuBoss.Burn or node is GozuBoss.FireLine).size(), 0)


func test_the_hero_is_out_of_the_picture_while_he_changes(phase: int = use_parameters([1, 2])) -> void:
	await _start(Vector3(0, 0, -7))
	if phase == 2:
		_gozu.enter_phase(2)
		_gozu.grip_cage(null)
		_gozu.flail.tear()
		_gozu.flail.take()
	_gozu.state_machine.change_state(&"Idle")
	_gozu.global_position = Vector3(0, 0.05, -3)
	_player.global_position = Vector3(0, 0.05, -4.2)
	_player.stats.set_current(100.0, 100.0)
	_gozu.stats.current_health = 100.0 if phase == 2 else 180.0
	_gozu.state_machine.change_state(&"Shift")
	await wait_physics_frames(3)
	assert_true(_gozu.in_scene())
	assert_false(_player.visible, "not in the picture")
	assert_gt(_gozu.horizontal_distance_to(_player.global_position), 3.9, "stands elsewhere at once")
	var nearest := INF
	while is_instance_valid(_gozu._watch):
		await get_tree().process_frame
		for cage: Node3D in _gozu.cages:
			nearest = minf(nearest, GozuBoss.horizontal_distance_between(cage.global_position, _player.global_position))
	assert_true(_player.visible, "back")
	assert_true(_player.camera.current, "his own view again")
	assert_false(_player.is_talking)
	assert_gt(_gozu.horizontal_distance_to(_player.global_position), 3.9)
	assert_gt(nearest, GozuBoss.DROP_RADIUS + 0.3, "never under a cage")
	assert_eq(_player.stats.current_health, 100.0, "unharmed")
	await wait_seconds(0.2)
	assert_eq(_player.find_children("*", "Node", false, false).filter(func(node: Node) -> bool: return node is GozuBoss.Stage).size(), 0)


func test_reset_in_the_scene_brings_the_hero_back() -> void:
	await _start(Vector3(0, 0, -7))
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Shift")
	await wait_physics_frames(20)
	assert_false(_player.visible)
	_gozu.reset_fight()
	assert_eq(_state(_gozu), &"Idle")
	assert_eq(_gozu.phase, 1)
	assert_true(_player.visible)
	assert_true(_player.camera.current)
	assert_false(_player.is_talking)


func _ram(aside: float, before: Callable) -> void:
	_player.global_position = Vector3(aside, 0.05, -5)
	_player.velocity = Vector3.ZERO
	_gozu.global_position = Vector3(0, 0.05, 0)
	_gozu.rotation = Vector3.ZERO
	before.call()
	_gozu.state_machine.change_state(&"Charge")
	var charge := _gozu.state_machine.current_state
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) != &"Charge" or (charge._elapsed > charge._brace and charge._elapsed > charge._run_end), 4.0))


func test_his_charge_runs_the_hero_over_once(phase: int = use_parameters([1, 3])) -> void:
	await _start(Vector3(9, 0, -9))
	_gozu.enter_phase(phase)
	watch_signals(_player.hurtbox)
	await _ram(0.1, func() -> void: pass)
	assert_signal_emit_count(_player.hurtbox, "hit_received", 1)
	assert_lt(_gozu.global_position.z, -6.5, "ran on")
	assert_eq(_state_of_player(), &"Hurt", "he lies there")
	assert_true(_player.hurtbox.is_spared())
	assert_gt(absf(_player.global_position.x), 0.7, "thrown aside")
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state_of_player() == &"Idle", 2.0), "gets up")
	await wait_physics_frames(3)
	assert_eq(_player.get_collision_exceptions().size(), 0, "solid again")
	assert_eq(_gozu.get_collision_exceptions().size(), 0)


func test_a_guard_still_stops_his_charge() -> void:
	await _start(Vector3(9, 0, -9))
	_player.global_position = Vector3(0, 0.05, -2.6)
	_gozu.global_position = Vector3(0, 0.05, 0)
	_gozu.rotation = Vector3.ZERO
	Input.action_press(&"block")
	await wait_seconds(0.6)
	_gozu.state_machine.change_state(&"Charge")
	await wait_seconds(1.4)
	Input.action_release(&"block")
	assert_gt(_gozu.global_position.z, -2.6, "held")


func test_after_a_charge_nobody_stands_in_him() -> void:
	await _start(Vector3(9, 0, -9))
	_add_box(Vector3(0, 1.5, -5.75), Vector3(12, 3, 0.6))
	await _ram(0.0, func() -> void: _player.hurtbox.spare(5.0))
	await wait_seconds(0.8)
	assert_gt(_gozu.horizontal_distance_to(_player.global_position), 0.8)
	assert_eq(_player.get_collision_exceptions().size(), 0)


func test_the_pillar_before_him_turns_clear_for_the_blow_and_comes_back() -> void:
	await _start(Vector3(0, 0, -1.5))
	_player.global_position = Vector3(0.65, 0.05, -2.5)
	_player.spring_arm_pivot.rotation.y = PI
	_player.settle_camera()
	_player.camera.make_current()
	await wait_physics_frames(4)
	var stone: MeshInstance3D = _pillar.get_node(^"Model").find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(stone.transparency, 0.0)
	_gozu.stats.current_health = _gozu.phase_two_health - 1.0
	_gozu.state_machine.change_state(&"Chase")
	_gozu._meet_border()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return stone.transparency > 0.5, 2.0), "clear")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return stone.transparency == 0.0, 12.0), "stone again")


func _state_of_player() -> StringName:
	return _player.state_machine.current_state.name
