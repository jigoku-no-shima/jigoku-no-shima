extends "res://dev/test/boss_yard.gd"

const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GOZU_SMASH := preload("res://characters/enemies/gozu/gozu_smash.tres")
const GOZU_SWING := preload("res://characters/enemies/gozu/gozu_swing.tres")
const GOZU_RUSH := preload("res://characters/enemies/gozu/gozu_rush.tres")
const ENMA_FLOP := preload("res://characters/enemies/enma/enma_belly_flop.tres")
const MEZU_SWEEP := preload("res://characters/enemies/mezu/mezu_sweep.tres")
const FIGHTING := [&"Alert", &"Chase", &"Attack", &"Charge"]
const FAR_AWAY := Vector3(-60, 0.05, 0)


func _real_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	_root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	player.set_checkpoint(FAR_AWAY)
	assert_true(await wait_until(player.is_on_floor, 2.0), "player landed")
	return player


func _wake_enma() -> void:
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})


func test_bosses_stand_down_while_player_is_dead(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var player := await _real_player()
	var boss: ArenaBoss = await _spawn(scene, Vector3(5, 0, 0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(boss) in FIGHTING, 3.0), "fighting")
	boss.global_position = Vector3(3, 0, 3)
	boss.stats.take_damage(boss.stats.get_stat(StatNames.MAX_HEALTH) / 2.0)
	var hurt := boss.stats.current_health
	await wait_physics_frames(1)
	player.stats.take_damage(player.stats.get_stat(StatNames.MAX_HEALTH))
	await wait_physics_frames(2)
	assert_eq(_state(boss), &"Idle")
	assert_false(boss.hitbox.monitoring, "hitbox off")
	assert_null(boss.get_target())
	var states: Array[StringName] = []
	var record := func(_from: State, to: State) -> void: states.append(to.name)
	boss.state_machine.state_changed.connect(record)
	await wait_seconds(1.0)
	boss.state_machine.state_changed.disconnect(record)
	assert_eq(player.state_machine.current_state.name, &"Dead", "still inside the death linger")
	assert_eq(states, [] as Array[StringName], "never fought the dead player")
	assert_gt(boss.global_position.distance_to(Vector3(5, 0, 0)), 1.0, "no snap to spawn on death")
	assert_eq(boss.stats.current_health, hurt, "no heal on death")
	var back := func() -> bool: return player.state_machine.current_state.name != &"Dead"
	assert_true(await Fixtures.wait_for(get_tree(), back, player.death_linger + 1.0), "respawned")
	await wait_physics_frames(3)
	assert_lt(boss.global_position.distance_to(Vector3(5, 0, 0)), 0.1, "reset on respawn")
	assert_eq(boss.stats.current_health, boss.stats.get_stat(StatNames.MAX_HEALTH))


func test_enemy_drops_a_dead_player() -> void:
	var player := await _real_player()
	var enemy := await _spawn(GAKI, Vector3(4, 0, 0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(enemy) in FIGHTING, 3.0), "fighting")
	player.stats.take_damage(player.stats.get_stat(StatNames.MAX_HEALTH))
	assert_null(enemy.get_target())
	assert_false(enemy.can_notice_target())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _state(enemy) in FIGHTING, 1.9), "gave up")


func test_arena_boss_turn_is_capped_then_locked() -> void:
	var player := _stub_player(PARKED)
	var boss: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	boss.rotation.y = 0.0
	player.global_position = Vector3(4, 0, 0)
	boss.use_attack(GOZU_SMASH)
	boss.state_machine.change_state(&"Attack")
	var attack: State = boss.state_machine.current_state
	var rate := deg_to_rad(GOZU_SMASH.turn_rate)
	var lock_at := GOZU_SMASH.turn_until / boss.current_pace
	while attack._elapsed < lock_at - 0.05:
		await wait_physics_frames(1)
		assert_lte(absf(angle_difference(0.0, boss.rotation.y)), rate * attack._elapsed * 1.3 + 0.001, "turn capped")
	assert_gt(absf(boss.rotation.y), 0.3, "turned toward the player")
	assert_lt(absf(boss.rotation.y), PI / 2.0 - 0.1, "not yet facing the player")
	await wait_physics_frames(6)
	assert_true(attack._elapsed > lock_at and attack._elapsed < boss.attack_hit_start, "locked, before the hit")
	var yaw := boss.rotation.y
	var marked := boss.marker._base.global_position
	assert_true(boss.marker.top_level, "marker left on the ground")
	player.global_position = Vector3(-4, 0, 0)
	await wait_seconds(0.25)
	assert_lt(attack._elapsed, boss.attack_hit_start, "still winding up")
	assert_almost_eq(boss.rotation.y, yaw, 0.0001, "aim locked")
	assert_lt(boss.marker._base.global_position.distance_to(marked), 0.05, "marker stays put")


func test_cedar_aims_once_and_marker_stays() -> void:
	var player := _stub_player(PARKED)
	var cedar: CedarBoss = await _spawn(CEDAR, Vector3.ZERO)
	cedar.rotation.y = 0.0
	player.global_position = Vector3(3, 0, 0)
	cedar.choose_melee_attack()
	cedar.state_machine.change_state(&"Attack")
	await wait_physics_frames(1)
	assert_gt((-cedar.global_basis.z).dot(Vector3.RIGHT), 0.99, "faces the player at once")
	assert_true(cedar.marker.is_showing())
	assert_true(cedar.marker.top_level, "marker on the ground")
	var yaw := cedar.rotation.y
	var marked := cedar.marker.global_transform
	for spot in [Vector3(0, 0, 3), Vector3(-3, 0, 0)]:
		player.global_position = spot
		await wait_seconds(0.25)
		assert_almost_eq(cedar.rotation.y, yaw, 0.0001, "no turning")
		assert_true(cedar.marker.global_transform.is_equal_approx(marked), "marker stays put")
	assert_lt(cedar.state_machine.current_state._elapsed, cedar.attack_hit_start, "checked inside the wind-up")


func test_boss_turns_to_the_player_before_attacking() -> void:
	var player := _stub_player(PARKED)
	var boss: MezuBoss = await _spawn(MEZU, Vector3.ZERO)
	boss.begin_phase(2)
	boss.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -1.7)
	assert_eq(boss.available_attacks().size(), boss.attacks.size(), "all of them in front")
	player.global_position = Vector3(0, 0, 2.6)
	assert_eq(boss.available_attacks().size(), 0, "none behind it")
	assert_false(boss.attack_reaches(2.6))
	player.global_position = Vector3(0, 0, 1.3)
	for attack in boss.available_attacks():
		assert_eq(attack.area, BossAttack.Area.CIRCLE, "only the sweep")
	assert_eq(boss.available_attacks().size(), 1)


func test_marker_shows_its_full_reach_from_the_start() -> void:
	_stub_player(PARKED)
	var boss: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	boss.rotation.y = 0.0
	(boss.get_player() as Node3D).global_position = Vector3(0, 0, -5)
	for attack: BossAttack in [GOZU_SWING, GOZU_SMASH]:
		boss.global_position = Vector3.ZERO
		boss.use_attack(attack)
		boss.state_machine.change_state(&"Attack")
		var first := _marker_end(boss)
		while boss.state_machine.current_state._elapsed < boss.attack_hit_start - 0.03:
			await wait_physics_frames(1)
			assert_almost_eq(_marker_end(boss), first, 0.15, "end stays put")
		assert_lt(boss.global_position.z, -0.5, "it did step")
		boss.state_machine.change_state(&"Chase")


func _marker_end(boss: ArenaBoss) -> float:
	var base: DangerMarker.Part = boss.marker._base
	return base.global_position.z - base.size.z / 2.0


func _marker_rgb(marker: DangerMarker) -> Color:
	var shown: Color = marker._base.modulate
	return Color(shown.r, shown.g, shown.b)


func test_unblockable_marker_is_crimson() -> void:
	var holder := Node3D.new()
	_root.add_child(holder)
	var marker := DangerMarker.new()
	holder.add_child(marker)
	var attack := BossAttack.new()
	marker.show_attack(attack)
	assert_true(_marker_rgb(marker).is_equal_approx(DangerMarker.COLOR), "blockable keeps its red")
	attack.unblockable = true
	marker.show_attack(attack)
	assert_true(_marker_rgb(marker).is_equal_approx(DangerMarker.UNBLOCKABLE_COLOR), "unblockable is crimson")
	assert_false(DangerMarker.UNBLOCKABLE_COLOR.is_equal_approx(DangerMarker.COLOR))


func test_gozu_rush_thrust_from_mid_range(distance: float = use_parameters([3.0, 3.5, 4.0])) -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	assert_true(gozu.has_anim(GOZU_RUSH.anim))
	assert_has(gozu.attacks, GOZU_RUSH)
	player.global_position = Vector3(0, 0, -distance)
	gozu.start_charge_cooldown()
	assert_gt(distance, gozu.attack_range, "beyond plain reach")
	assert_true(gozu.attack_reaches(gozu.distance_to_player()))
	gozu.state_machine.change_state(&"Chase")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(gozu) == &"Attack", 1.0), "attacks")
	assert_eq(gozu.current_attack, GOZU_RUSH)


func test_mezu_keeps_plain_reach() -> void:
	_stub_player(Vector3(0, 0, 60))
	var mezu: ArenaBoss = await _spawn(MEZU, Vector3.ZERO)
	mezu.rotation.y = PI
	for case: Array in [[mezu.attack_range, true], [mezu.attack_range + 0.3, false]]:
		mezu.get_player().global_position = Vector3(0, 0, case[0])
		await wait_physics_frames(30)
		assert_eq(mezu.attack_reaches(case[0]), case[1])


func test_mezu_thrust_warning_is_long_enough_to_dodge() -> void:
	_stub_player(PARKED)
	var mezu: ArenaBoss = await _spawn(MEZU, Vector3.ZERO)
	assert_has(mezu.attacks, MEZU_THRUST)
	mezu.use_attack(MEZU_THRUST)
	assert_almost_eq(mezu.attack_hit_start, 0.58, 0.01)


func test_mezu_backs_off_facing_the_player_then_comes_in_again() -> void:
	var player := _stub_player(PARKED)
	var mezu: ArenaBoss = await _spawn(MEZU, Vector3.ZERO)
	mezu.combo_chance = 0.0
	mezu.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -1.3)
	mezu.use_attack(MEZU_THRUST)
	mezu.state_machine.change_state(&"Attack")
	var attack: State = mezu.state_machine.current_state
	while _state(mezu) == &"Attack" and attack._elapsed < mezu.attack_duration:
		await get_tree().physics_frame
	var stood := mezu.global_position
	while _state(mezu) == &"Attack":
		await get_tree().physics_frame
	assert_eq(_state(mezu), &"Chase")
	assert_lt(mezu.global_position.distance_to(stood), 0.1, "pauses where it struck")
	player.global_position = mezu.global_position + Vector3(0.8, 0, -1.1)
	var near := mezu.distance_to_player()
	var farthest := near
	for i in int(mezu.space_time * 60.0) - 2:
		await get_tree().physics_frame
		assert_eq(_state(mezu), &"Chase", "no attack while it gives room")
		farthest = maxf(farthest, mezu.distance_to_player())
		if i > 1:
			assert_eq(mezu.anim_player.current_animation, "walk", "no flash of the idle clip")
		if i > 15:
			assert_lt(mezu._player_angle(), 10.0, "faces the player")
	assert_gt(farthest, near + 1.0, "backed off")
	assert_lt(farthest, mezu.space_distance + 0.6, "not too far")
	player.global_position = mezu.global_position - mezu.global_basis.z * 5.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(mezu) == &"Attack", 3.0), "attacks again")
	assert_lt(mezu.distance_to_player(), mezu.attack_range + 0.3, "came in first")


func test_mezu_double_thrust_follows_a_player_who_sidesteps() -> void:
	var player := _stub_player(PARKED)
	var mezu: ArenaBoss = await _spawn(MEZU, Vector3.ZERO)
	mezu.combo_chance = 1.0
	mezu.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -2.0)
	mezu.use_attack(MEZU_THRUST)
	mezu.state_machine.change_state(&"Attack")
	var attack: State = mezu.state_machine.current_state
	while attack._elapsed < mezu.attack_hit_end:
		await get_tree().physics_frame
	player.global_position = mezu.global_position + Vector3(0, 0, -2.0).rotated(Vector3.UP, deg_to_rad(35.0))
	assert_gt(mezu._player_angle(), 30.0, "stepped out of the first thrust")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return attack._combo == 1, 1.0), "second thrust")
	assert_eq(mezu.current_attack, mezu.combo_attack)
	assert_lt(mezu._player_angle(), ArenaBoss.AIM_ANGLE, "aimed at the new spot")
	assert_true(mezu.marker.is_showing(), "with its own warning")
	assert_almost_eq(mezu.attack_hit_start, 0.58, 0.01)


func test_gozu_does_not_turn_after_a_strike() -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	gozu.combo_chance = 0.0
	gozu.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -2.0)
	gozu.use_attack(GOZU_SWING)
	gozu.state_machine.change_state(&"Attack")
	var attack: State = gozu.state_machine.current_state
	while attack._elapsed < gozu.attack_hit_end:
		await get_tree().physics_frame
	var yaw := gozu.rotation.y
	player.global_position = gozu.global_position + Vector3(2, 0, 0)
	await wait_seconds(0.3)
	assert_almost_eq(gozu.rotation.y, yaw, 0.0001)


func test_mezu_spins_from_his_second_phase() -> void:
	var player := _stub_player(PARKED)
	var mezu: MezuBoss = await _spawn(MEZU, Vector3.ZERO)
	mezu.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -1.7)
	assert_has(mezu.available_attacks(), MEZU_THRUST)
	assert_does_not_have(mezu.available_attacks(), MEZU_SWEEP)
	mezu.begin_phase(2)
	assert_has(mezu.available_attacks(), MEZU_SWEEP)


func test_strike_reaches_as_far_and_as_low_as_the_weapon(case: Array = use_parameters([[MEZU, MEZU_THRUST], [GOZU, GOZU_SWING]])) -> void:
	_stub_player(Vector3(0, 0, -1.5))
	var boss: ArenaBoss = await _spawn(case[0], Vector3.ZERO)
	var attack: BossAttack = case[1]
	boss.state_machine.change_state(&"Idle")
	boss.rotation.y = 0.0
	boss.use_attack(attack)
	boss.state_machine.change_state(&"Attack")
	var state: State = boss.state_machine.current_state
	var weapon: Node3D = boss.get_node(^"Model").find_child(boss.weapon)
	var farthest := 0.0
	var lowest := INF
	while state._elapsed < boss.attack_hit_end:
		await get_tree().process_frame
		if state._elapsed > boss.attack_hit_start:
			var tip := boss.to_local(weapon.to_global(Vector3.FORWARD))
			farthest = maxf(farthest, -tip.z)
			lowest = minf(lowest, tip.y)
	assert_almost_eq(farthest, attack.near_edge + attack.length, 0.3, "the marked strip ends at the tip")
	assert_between(lowest, attack.hit_bottom, 0.95, "swings at the player, not over their head")


func test_other_bosses_do_not_back_off(scene: PackedScene = use_parameters([GOZU, ENMA, CEDAR])) -> void:
	if scene == ENMA:
		_wake_enma()
	elif scene == CEDAR:
		Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": 1}})
	var player := _stub_player(PARKED)
	var boss: Boss = await _spawn(scene, Vector3.ZERO)
	assert_true(boss.is_fighting(), "awake")
	boss.set(&"combo_chance", 0.0)
	boss.rotation.y = 0.0
	player.global_position = Vector3(0, 0, -boss.attack_range * 0.8)
	await wait_physics_frames(1)
	boss.choose_melee_attack()
	boss.state_machine.change_state(&"Attack")
	await wait_physics_frames(1)
	boss.state_machine.change_state(&"Chase")
	var from := boss.global_position.z
	var again := -1
	for i in 60:
		await get_tree().physics_frame
		assert_lt(boss.global_position.z, from + 0.1, "gives no ground")
		if again < 0 and _state(boss) == &"Attack":
			again = i
	assert_between(again, 0, 10, "straight back in")


func test_enma_belly_flop_hurtbox_and_stun(enraged: bool = use_parameters([false, true])) -> void:
	_wake_enma()
	_stub_player(PARKED)
	var enma: EnmaBoss = await _spawn(ENMA, Vector3.ZERO)
	enma.rotation.y = 0.0
	if enraged:
		enma.stats.take_damage(enma.stats.get_stat(StatNames.MAX_HEALTH) * 0.7)
	assert_eq(enma.is_enraged(), enraged)
	enma.phase = 3 if enraged else 2
	var probe := Area3D.new()
	probe.collision_mask = 4
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.4
	shape.shape = ball
	probe.add_child(shape)
	_root.add_child(probe)
	enma.use_attack(ENMA_FLOP)
	enma.state_machine.change_state(&"Attack")
	var attack: State = enma.state_machine.current_state
	var landed := func() -> bool: return attack._elapsed > enma.attack_hit_end
	assert_true(await Fixtures.wait_for(get_tree(), landed, 3.0), "flop landed")
	var ahead := -enma.global_basis.z * 4.2 + Vector3.UP
	probe.global_position = enma.global_position + ahead
	await wait_physics_frames(3)
	assert_eq(_state(enma), &"Attack")
	assert_true(enma.hurtbox.monitorable, "awake")
	assert_true(probe.overlaps_area(enma.hurtbox), "lying body hittable")
	var stunned := func() -> bool: return _state(enma) == &"Stunned"
	assert_true(await Fixtures.wait_for(get_tree(), stunned, enma.attack_duration), "stunned after the flop")
	probe.global_position = enma.global_position + ahead
	await wait_physics_frames(3)
	assert_false(probe.overlaps_area(enma.hurtbox), "hurtbox back on the standing body")
	probe.global_position = enma.global_position + Vector3.UP
	await wait_physics_frames(3)
	assert_true(probe.overlaps_area(enma.hurtbox), "standing body hittable")
	await wait_seconds(1.2)
	assert_eq(_state(enma), &"Stunned", "stays stunned")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not stunned.call(), 0.6), "gets up")


func test_enma_stunned_after_leap() -> void:
	_wake_enma()
	var player := _stub_player(PARKED)
	var enma: EnmaBoss = await _spawn(ENMA, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -9)
	enma.state_machine.change_state(&"Leap")
	assert_eq(_state(enma), &"Leap")
	var stunned := func() -> bool: return _state(enma) == &"Stunned"
	assert_true(await Fixtures.wait_for(get_tree(), stunned, 3.5), "stunned after landing")
	assert_true(enma.hurtbox.monitorable, "hittable")
	await wait_seconds(1.2)
	assert_eq(_state(enma), &"Stunned")


func _arena(radius: float) -> Area3D:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 12.0
	shape.shape = cylinder
	area.add_child(shape)
	_root.add_child(area)
	return area


func test_arena_boss_notices_player_anywhere_in_its_arena() -> void:
	var boss: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	boss.arena = _arena(30.0)
	_add_box(Vector3(12, 2, 0), Vector3(1, 4, 6))
	var player := _stub_player(Vector3(25, 0, 0))
	await wait_physics_frames(3)
	assert_gt(player.global_position.distance_to(boss.global_position), boss.aggro_range, "beyond aggro range")
	assert_false(boss.can_see_player(), "behind cover")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(boss) in FIGHTING, 3.0), "fights a player inside its arena")


func test_arena_boss_ignores_player_outside_its_arena() -> void:
	var boss: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	boss.arena = _arena(8.0)
	_stub_player(Vector3(12, 0, 0))
	await wait_physics_frames(3)
	assert_lt(Vector3(12, 0, 0).length(), boss.aggro_range, "within aggro range")
	await wait_seconds(1.0)
	assert_eq(_state(boss), &"Idle", "stays put while the player is outside the arena")


func test_round_warning_glows_only_inside_the_circle() -> void:
	var marker := DangerMarker.new()
	add_child_autofree(marker)
	marker.show_circle(0.0, 2.0, 0.5, 0.6)
	var glow := marker._base.texture_albedo.get_image()
	assert_eq(glow.get_pixel(0, 0).get_luminance(), 0.0, "corner")
	assert_eq(glow.get_pixel(DangerMarker.TEXTURE_SIZE / 2, DangerMarker.TEXTURE_SIZE / 2).get_luminance(), 1.0, "middle")


func test_smash_mark_lies_where_the_hit_lands(case: Array = use_parameters([["touching", 0.87, 0.0], ["at reach", 2.2, 0.0], ["touching, off to one side", 0.87, 0.4], ["leaves after the lock", 0.87, 0.0]])) -> void:
	var player := await _real_player()
	player.global_position = PARKED
	var boss: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	boss.state_machine.change_state(&"Chase")
	boss.rotation.y = 0.0
	player.global_position = Vector3(0, 0.05, -float(case[1])).rotated(Vector3.UP, case[2])
	await wait_physics_frames(2)
	boss.use_attack(GOZU_SMASH)
	boss.state_machine.change_state(&"Attack")
	boss.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	var attack: State = boss.state_machine.current_state
	while attack._elapsed < boss.attack_hit_start:
		if case[0] == "leaves after the lock" and attack._locked:
			player.global_position = PARKED
		await wait_physics_frames(1)
	var off := (boss.marker._base.global_position - boss.hitbox_shape.global_position) * Vector3(1, 0, 1)
	assert_true(boss.marker.is_showing(), "mark showing")
	assert_lt(off.length(), 0.12, "%s: mark on the hit" % case[0])


func test_gozu_attacks_a_player_who_circles_him_in_contact(way: float = use_parameters([1.0, -1.0])) -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	gozu.rotation.y = 0.0
	gozu._charge_wait = 99.0
	player.collision_layer = 0
	var angle := PI / 2.0
	player.global_position = gozu.global_position + Vector3.FORWARD.rotated(Vector3.UP, angle) * 0.95
	gozu._target = player
	gozu.state_machine.change_state(&"Chase")
	var frames := 0
	while _state(gozu) == &"Chase" and frames < 180:
		angle += way * 3.3 / Engine.physics_ticks_per_second
		player.global_position = gozu.global_position + Vector3.FORWARD.rotated(Vector3.UP, angle) * 0.95
		await get_tree().physics_frame
		frames += 1
	assert_eq(_state(gozu), &"Attack", "attacks within 3 s")


func test_only_gozu_turns_faster_and_only_in_contact() -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -0.95)
	assert_true(gozu.touches_player())
	player.global_position = Vector3(0, 0, -1.5)
	assert_false(gozu.touches_player(), "not at arm's length")
	assert_gt(gozu.touch_turn_rate, 0.0)
	for scene: PackedScene in [MEZU, ENMA]:
		var other: ArenaBoss = scene.instantiate()
		assert_eq(other.touch_turn_rate, 0.0)
		other.free()


func test_only_gozu_strikes_ahead_of_a_walker_who_touches_him() -> void:
	var player := _stub_player(PARKED)
	for scene: PackedScene in [GOZU, MEZU]:
		var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
		boss.set_physics_process(false)
		for reach: float in [0.95, 2.0]:
			player.global_position = boss.global_position + Vector3.FORWARD * reach
			boss._circled_for = 0.0
			boss._player_moving = Vector3.RIGHT * 2.8
			boss._watch_circling(player, boss.cut_off_delay)
			assert_eq(boss.is_circled(), scene == GOZU and reach < 1.0, "%s at %.2f m" % [boss.name, reach])
		player.global_position = PARKED
		boss.free()
