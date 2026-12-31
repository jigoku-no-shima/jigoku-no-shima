extends "res://dev/test/combat_yard.gd"

const BrokenGround := preload("res://systems/combat/broken_ground.gd")
const BAR := preload("res://ui/boss_bar/boss_bar.tscn")
const ZIGZAG := 7.5


func _flee_sideways(boss: Boss, frame: int) -> void:
	var toward := (_player.global_position - boss.global_position) * Vector3(1, 0, 1)
	var way := toward.normalized().cross(Vector3.UP) * (1.0 if frame / 9 % 2 == 0 else -1.0)
	_player.global_position += way * ZIGZAG / 60.0
	_player.velocity = way * ZIGZAG


func test_a_blow_is_marked_at_once_and_lands_there(kind: PackedScene = use_parameters([MEZU, GOZU, ENMA, GIANT])) -> void:
	var boss: ArenaBoss = await _begin(kind, Vector3(1.0, 0.05, -2.2), ENMA_WAKES if kind == ENMA else {})
	_player.stats.set_current(9999.0, 9999.0)
	_player.hurtbox.ignores_hits = true
	var all: Array[BossAttack] = boss.attacks.duplicate()
	if kind == MEZU:
		all.append_array(boss.fog_attacks)
	for attack in all:
		boss.state_machine.change_state(&"Idle")
		_hold(boss)
		boss.velocity = Vector3.ZERO
		boss.global_position = Vector3(0, 0.05, 0)
		boss.rotation.y = 0.0
		_player.global_position = Vector3(1.0, 0.05, -2.4)
		await wait_physics_frames(3)
		boss._target = _player
		boss.use_attack(attack)
		boss.state_machine.change_state(&"Attack")
		boss.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
		await get_tree().physics_frame
		var state := boss.state_machine.current_state
		var place := boss.marker._base.global_position
		var last := boss.marker.global_rotation.y
		assert_true(boss.marker.is_showing(), attack.anim)
		var frame := 0
		while boss.state_machine.current_state == state and not state._hit_active and frame < 200:
			_flee_sideways(boss, frame)
			await get_tree().physics_frame
			frame += 1
			assert_lt(boss.marker._base.global_position.distance_to(place), 0.1, "%s: the mark never jumps" % attack.anim)
			place = boss.marker._base.global_position
			assert_lt(absf(angle_difference(last, boss.marker.global_rotation.y)), deg_to_rad(1.3 if kind == GIANT else 0.6), "%s: and only creeps" % attack.anim)
			last = boss.marker.global_rotation.y
		var off := boss.marker._base.global_position - boss.hitbox_shape.global_position
		var facing := -boss.hitbox_shape.global_basis.z
		if attack.area == BossAttack.Area.STRIP:
			assert_lt(absf(off.dot(facing.cross(Vector3.UP))), 0.25, "%s: beside the hit" % attack.anim)
		elif attack.area == BossAttack.Area.CIRCLE:
			assert_lt(Vector2(off.x, off.z).length(), 0.2, "%s: on the hit, %s, after %d frames, he is at %s" % [attack.anim, off, frame, boss.global_position])
		assert_lt((-boss.marker.global_basis.z).angle_to(facing), 0.02, "%s: same way" % attack.anim)


func test_a_charge_lane_only_creeps(kind: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var boss: ArenaBoss = await _begin(kind, Vector3(0, 0.05, -6.2))
	boss.rotation.y = 0.0
	boss._target = _player
	boss.state_machine.change_state(&"Charge")
	await get_tree().physics_frame
	var last := boss.marker.global_rotation.y
	var frame := 0
	while not boss.hitbox.monitoring and frame < 120:
		_flee_sideways(boss, frame)
		await get_tree().physics_frame
		frame += 1
		assert_lt(absf(angle_difference(last, boss.marker.global_rotation.y)), deg_to_rad(0.6))
		last = boss.marker.global_rotation.y
	assert_almost_eq(angle_difference(boss.rotation.y, last), 0.0, 0.01, "he runs down it")


func test_a_following_circle_never_dashes() -> void:
	var mark := DangerMarker.new()
	_root.add_child(mark)
	mark.show_circle(0.0, 2.0, 3.0, 3.1, false)
	var last := mark.global_position
	for i in 90:
		mark.glide_to(Vector3(8.0 if i / 12 % 2 == 0 else -8.0, 0, 0), 1.0 / 60.0)
		assert_lt(mark.global_position.distance_to(last) * 60.0, 3.6)
		last = mark.global_position


func test_a_lane_follows_rising_ground_and_ends_at_a_wall() -> void:
	var boss: ArenaBoss = await _begin(MEZU, PARKED)
	var slope := _add_box(Vector3(0, 0.6, -9), Vector3(8, 1, 14))
	slope.rotation.x = deg_to_rad(12)
	_add_box(Vector3(12, 1.5, 0), Vector3(1, 3, 8))
	await wait_physics_frames(2)
	boss.global_position = Vector3(0, 0.05, 1)
	assert_gt(boss.room_ahead(Vector3.FORWARD, 8.0), 7.5, "up the slope")
	assert_between(boss.room_ahead(Vector3.RIGHT, 14.0), 10.0, 11.5, "to the wall")


func test_nothing_starts_from_too_far_away_at_a_circling_player(kind: PackedScene = use_parameters([MEZU, GOZU, GIANT])) -> void:
	var boss: ArenaBoss = await _begin(kind, Vector3(0, 0.05, -4.4))
	_hold(boss)
	boss.rotation.y = 0.0
	boss._circled_for = 99.0
	boss._circling = 1.0
	boss._swings_left = 1
	for away: float in [3.0, 3.6, 4.4]:
		_player.global_position = Vector3(0, 0.05, -away)
		if not boss.attack_reaches(boss.distance_to_player()):
			continue
		for i in 12:
			boss._circled_for = 99.0
			boss._swings_left = 1
			if not boss.attack_reaches(boss.distance_to_player()):
				break
			boss.choose_melee_attack()
			assert_true(boss._spans(boss.current_attack, boss.distance_to_player()), "%s from %.1f m" % [boss.current_attack.anim, away])


func test_the_bar_shows_where_he_changes() -> void:
	var boss := await _begin(GOZU)
	var bar: BossBar = BAR.instantiate()
	_root.add_child(bar)
	bar.set_phases(boss.phase_borders())
	assert_eq(bar._marks.borders.size(), 2)
	assert_almost_eq(bar._marks.borders[0], 185.0 / 260.0, 0.001)
	bar.set_health(1.0, 1.0, 0.0)
	assert_eq(bar._marks._bursts.size(), 0)
	bar.set_health(0.6, 1.0, 0.0)
	await wait_process_frames(2)
	assert_has(bar._marks._bursts, 0, "the first diamond goes")
	assert_does_not_have(bar._marks._bursts, 1)


func test_broken_ground_goes_away_again() -> void:
	var skip: Array[RID] = []
	var broken := BrokenGround.spawn(_root, Vector3.ZERO, Vector3.UP, 1.0, &"dirt", skip, [Vector3(0, 0, 0.6)] as Array[Vector3])
	assert_between(broken.get_child_count(), 3, 8)
	for slab: Node3D in broken.get_children():
		assert_gt(Vector2(slab.global_position.x, slab.global_position.z - 0.6).length(), BrokenGround.FEET - 0.01, "not under his feet")
	var gone := [false]
	broken.tree_exited.connect(func() -> void: gone[0] = true)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gone[0], 5.0))


func test_a_mark_lies_on_the_slope_and_not_on_what_stands_there() -> void:
	var slope := _add_box(Vector3(0, 0.3, -6), Vector3(12, 1, 10))
	slope.rotation.x = deg_to_rad(10)
	_add_box(Vector3(0.4, 1.0, -4), Vector3(1, 4, 1))
	await wait_physics_frames(2)
	var mark := DangerMarker.new()
	_root.add_child(mark)
	mark.show_strip(2.0, 0.0, 8.0, 1.0, 1.2)
	await wait_physics_frames(2)
	var points: PackedVector3Array = (mark._sheet.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top := 0.0
	for point in points:
		top = maxf(top, point.y)
	assert_between(top, 0.3, 1.7, "up the slope, never on the block")
