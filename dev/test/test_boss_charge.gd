extends "res://dev/test/boss_yard.gd"

class Walker extends CharacterBody3D:
	var going := Vector3.ZERO
	var around: Node3D
	var ring := 0.0

	func _physics_process(_delta: float) -> void:
		velocity = going
		if around != null:
			var out := (global_position - around.global_position) * Vector3(1.0, 0.0, 1.0)
			var pull := clampf(ring - out.length(), -0.6, 0.6) if ring > 0.0 else 0.0
			velocity = (out.normalized().rotated(Vector3.UP, PI / 2.0) + out.normalized() * pull).normalized() * going.length()
		move_and_slide()


func _walker(at: Vector3) -> Walker:
	var player := Walker.new()
	player.collision_mask = 0
	_add_player(player, at)
	return player


func _strikes(boss: ArenaBoss, attack: BossAttack, player: Node3D) -> bool:
	var spot := boss.to_local(player.global_position)
	return boss.hitbox.monitoring and absf(spot.x) < attack.width / 2.0 + ArenaBoss.PLAYER_REACH and -spot.z > attack.near_edge and -spot.z < attack.near_edge + attack.length


func _watch(boss: ArenaBoss, player: Node3D) -> void:
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(20)
	boss.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	boss.look_at(player.global_position)


func test_gozu_charge_lane_stops_short_of_a_wall() -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	var full := gozu.charge_lane_length(gozu.charge_speed * gozu.charge_run_time())
	_add_box(Vector3(0, 1.5, -5), Vector3(4, 3, 0.4))
	await wait_physics_frames(2)
	player.global_position = Vector3(0, 0, -6.5)
	assert_false(gozu.wants_charge(6.5), "the wall is in the way")
	var states: Array[StringName] = []
	var record := func(_from: State, to: State) -> void: states.append(to.name)
	gozu.state_machine.state_changed.connect(record)
	gozu.state_machine.change_state(&"Charge")
	var lane: float = gozu.marker._size.y
	assert_lt(lane, full - 3.0, "lane cut short")
	assert_between(lane, 3.5, 5.5)
	var done := func() -> bool: return states.size() > 1
	assert_true(await Fixtures.wait_for(get_tree(), done, 4.0), "charge ended")
	gozu.state_machine.state_changed.disconnect(record)
	assert_lt(gozu.global_position.z, -3.0, "ran down the lane")
	assert_gt(gozu.global_position.z, -4.8 + 0.35, "stopped before the wall")
	assert_eq(states[1], &"Chase", "no stun when the lane was cut")


func test_gozu_does_not_charge_into_a_close_wall() -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -6.5)
	assert_true(gozu.wants_charge(6.5), "charges down an open lane")
	player.global_position = PARKED
	_add_box(Vector3(0, 1.5, -1.6), Vector3(6, 3, 0.4))
	await wait_physics_frames(2)
	player.global_position = Vector3(0, 0, -6.5)
	assert_false(gozu.wants_charge(6.5), "lane too short")
	var states: Array[StringName] = []
	var record := func(_from: State, to: State) -> void: states.append(to.name)
	gozu.state_machine.state_changed.connect(record)
	gozu.state_machine.change_state(&"Chase")
	await wait_seconds(1.0)
	gozu.state_machine.state_changed.disconnect(record)
	assert_does_not_have(states, &"Charge")
	assert_eq(_state(gozu), &"Chase")


func test_charge_meets_a_player_who_keeps_moving(case: Array = use_parameters([[MEZU, 3.0, false], [MEZU, 3.0, true], [GOZU, 3.0, false], [GOZU, 3.0, true]])) -> void:
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(case[0], Vector3.ZERO)
	player.global_position = Vector3(0, 0, -6.2)
	player.going = Vector3.RIGHT * float(case[1])
	player.around = boss if case[2] else null
	await _watch(boss, player)
	assert_true(boss.wants_charge(boss.distance_to_player()), "can reach them")
	boss.state_machine.change_state(&"Charge")
	var struck := false
	while _state(boss) == &"Charge" and not struck:
		await get_tree().physics_frame
		struck = _strikes(boss, boss.charge_attack, player)
	assert_true(struck, "keeping on walks into it")


func test_charge_locks_its_lane_in_time_to_step_out(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
	boss.set(&"phase", 3)
	boss.stats.set_current(80.0, 9999.0)
	assert_true(boss.is_enraged(), "at its fastest")
	player.global_position = Vector3(0, 0, -boss.charge_min_range)
	player.going = Vector3.RIGHT * 3.0
	await _watch(boss, player)
	boss.state_machine.change_state(&"Charge")
	var charge: State = boss.state_machine.current_state
	await wait_physics_frames(4)
	assert_true(boss.marker.top_level, "lane on the ground from the start")
	while not charge._locked:
		await get_tree().physics_frame
	await wait_physics_frames(ceili((charge._brace - charge._elapsed) * 60.0))
	assert_lt(boss.rotation.y, -0.1, "turned ahead of the player")
	var yaw := boss.rotation.y
	var since := 0.0
	while not _strikes(boss, boss.charge_attack, player) and _state(boss) == &"Charge":
		await get_tree().physics_frame
		since += 1.0 / 60.0
		assert_almost_eq(boss.rotation.y, yaw, 0.0001, "aim locked")
	assert_eq(_state(boss), &"Charge", "struck")
	assert_gt(since, 0.4, "time to dodge")


func _charge_walker(scene: PackedScene, change_at: float, change: Callable) -> Dictionary:
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -6.5)
	player.going = Vector3.RIGHT * 3.0
	player.around = boss
	await _watch(boss, player)
	boss.state_machine.change_state(&"Charge")
	var charge: State = boss.state_machine.current_state
	var seen := {"off": 0.0, "since": 0.0, "struck": false}
	while _state(boss) == &"Charge" and not seen["struck"]:
		await get_tree().physics_frame
		if not charge._locked:
			seen["off"] = absf(boss.marker.to_local(player.global_position).x)
			continue
		seen["since"] += 1.0 / 60.0
		if change.is_valid() and seen["since"] >= change_at:
			change.call(player, boss)
			change = Callable()
		seen["struck"] = _strikes(boss, boss.charge_attack, player)
	return seen


func test_charge_lane_stays_on_a_walking_player(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var seen := await _charge_walker(scene, 0.0, Callable())
	assert_between(seen["off"], 0.3, 1.4, "a step ahead as it locks, never away from them")
	assert_true(seen["struck"], "keeping on walks into it")


func test_charge_hits_a_player_who_stops(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var seen := await _charge_walker(scene, 0.1, func(player: Walker, _boss: ArenaBoss) -> void: player.going = Vector3.ZERO)
	assert_true(seen["struck"])


func test_charge_warns_a_player_who_walks_into_it(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var walk_in := func(player: Walker, boss: ArenaBoss) -> void:
		player.around = null
		player.going = (boss.global_position - player.global_position).normalized() * 3.0
	var seen := await _charge_walker(scene, 0.0, walk_in)
	assert_true(seen["struck"])
	assert_gt(seen["since"], 0.4, "time to dodge")


func test_charge_misses_a_player_who_sprints_out_in_time(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var seen := await _charge_walker(scene, 0.35, func(player: Walker, _boss: ArenaBoss) -> void: player.going = Vector3.RIGHT * 7.5)
	assert_false(seen["struck"])


func test_no_charge_at_a_player_it_cannot_reach(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
	for going: Vector3 in [Vector3.RIGHT * 7.5, Vector3.FORWARD * 7.5]:
		player.going = going
		player.global_position = Vector3(0, 0, -6.5) - going * 0.33
		await _watch(boss, player)
		assert_false(boss.wants_charge(6.5), "sprinting off along %s" % going)
	player.going = Vector3.ZERO
	player.global_position = Vector3(0, 0, -6.5)
	await _watch(boss, player)
	assert_true(boss.wants_charge(6.5), "standing still")
	boss.look_at(boss.global_position + Vector3.BACK)
	assert_false(boss.wants_charge(6.5), "behind it")


func test_thrust_meets_a_player_who_keeps_circling() -> void:
	var player := _walker(PARKED)
	var mezu: ArenaBoss = await _spawn(MEZU, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -2.6)
	player.going = Vector3.RIGHT * 3.0
	player.around = mezu
	await _watch(mezu, player)
	mezu.use_attack(MEZU_THRUST)
	mezu.state_machine.change_state(&"Attack")
	var attack: State = mezu.state_machine.current_state
	var struck := false
	while _state(mezu) == &"Attack" and attack._elapsed < mezu.attack_hit_end:
		await get_tree().physics_frame
		struck = struck or _strikes(mezu, MEZU_THRUST, player)
	assert_true(struck)


func _fight_circler(boss: ArenaBoss, player: Walker, ring: float, speed: float, seconds: float) -> Dictionary:
	player.global_position = Vector3(0, 0, -ring)
	player.going = Vector3.RIGHT * speed
	player.around = boss
	player.ring = ring
	boss.state_machine.change_state(&"Chase")
	var seen := {"attacks": 0, "hits": 0, "ahead": 0, "warning": 0.0, "circled": false}
	var elapsed := INF
	var struck := false
	var ahead := false
	for frame in int(seconds * 60.0):
		await get_tree().physics_frame
		boss.stats.set_current(9999.0, 9999.0)
		seen["circled"] = seen["circled"] or boss.is_circled()
		if _state(boss) not in [&"Attack", &"Charge"]:
			elapsed = INF
			continue
		var now: float = boss.state_machine.current_state._elapsed
		if now < elapsed:
			seen["attacks"] += 1
			struck = false
			ahead = _state(boss) == &"Attack" and boss.aims_ahead
			seen["ahead"] += int(ahead)
		elapsed = now
		if not struck and _strikes(boss, boss.current_attack, player):
			struck = true
			seen["hits"] += 1
			if ahead:
				seen["warning"] = now
				break
	return seen


func test_sprinting_in_circles_is_not_safe(case: Array = use_parameters([[MEZU, 2.4], [GOZU, 2.4], [GOZU, 3.0]])) -> void:
	seed(5)
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(case[0], Vector3.ZERO)
	var seen := await _fight_circler(boss, player, case[1], 7.5, 10.0)
	assert_gt(seen["ahead"], 0, "cuts them off")
	assert_gt(seen["hits"], 0, "strikes them")
	assert_lt(seen["hits"], seen["attacks"], "not every time")
	assert_gt(seen["warning"], 0.4, "time to dodge")


func test_walking_in_circles_is_no_sprint_circle(scene: PackedScene = use_parameters([MEZU, GOZU])) -> void:
	var player := _walker(PARKED)
	var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
	var seen := await _fight_circler(boss, player, 2.6, 3.0, 4.0)
	assert_gt(seen["attacks"], 1)
	assert_false(seen["circled"])
	assert_eq(seen["ahead"], 0)


func test_enma_does_not_cut_off() -> void:
	assert_null((autofree(ENMA.instantiate()) as ArenaBoss).cut_off_attack)


func test_gozu_stunned_by_a_wall_mid_charge() -> void:
	var player := _stub_player(PARKED)
	var gozu: ArenaBoss = await _spawn(GOZU, Vector3.ZERO)
	player.global_position = Vector3(0, 0, -9)
	gozu.state_machine.change_state(&"Charge")
	assert_gt(gozu.marker._size.y, 8.0, "open lane")
	await wait_physics_frames(35)
	assert_true(gozu.state_machine.current_state._locked, "wall appears too late to see")
	_add_box(Vector3(0, 1.5, -3), Vector3(4, 3, 0.4))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(gozu) == &"Stunned", 2.0), "stunned by the wall")
	assert_lt(gozu.global_position.z, -0.5, "ran before the wall")
	await wait_physics_frames(1)
	assert_false(gozu.hitbox.monitoring, "hitbox off")
	var health := gozu.stats.current_health
	gozu.hurtbox.take_hit(30.0, gozu.global_position + Vector3.BACK)
	assert_lt(gozu.stats.current_health, health, "hittable")
	await wait_seconds(1.2)
	assert_eq(_state(gozu), &"Stunned", "stays down a while")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(gozu) != &"Stunned", 0.6), "gets up")
