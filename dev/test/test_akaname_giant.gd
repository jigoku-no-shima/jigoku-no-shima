extends "res://dev/test/boss_yard.gd"

const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const SLAM := preload("res://characters/enemies/akaname_giant/giant_slam.tres")
const SWEEP := preload("res://characters/enemies/akaname_giant/giant_sweep.tres")
const CLAWS := preload("res://characters/enemies/akaname_giant/giant_claws.tres")
const FRENZY := preload("res://characters/enemies/akaname_giant/giant_frenzy.tres")
const DOUBLE := preload("res://characters/enemies/akaname_giant/giant_double_whip.tres")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")

var _hits := 0


func _giant(at: Vector3, step := 1) -> AkanameGiant:
	Missions.load_state({"active": ["foul_water"], "steps": {"foul_water": step}})
	Missions._popups.clear()
	var giant := GIANT.instantiate() as AkanameGiant
	giant.position = at
	_root.add_child(giant)
	await wait_physics_frames(3)
	return giant


func _hero(at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = at
	_root.add_child(player)
	_hits = 0
	player.hurtbox.hit_received.connect(func(damage: float) -> void: _hits += int(damage > 0.0))
	return player


func _hold(giant: AkanameGiant, attack: BossAttack) -> void:
	giant.combo_chance = 0.0
	giant.state_machine.change_state(&"Idle")
	giant.use_attack(attack)
	giant.state_machine.change_state(&"Attack")


func test_every_clip_it_uses_exists() -> void:
	var giant := await _giant(Vector3.ZERO)
	for clip: StringName in [&"idle", &"run", &"crawl", &"prowl_l", &"prowl_r", &"entrance", &"tub_break", &"wall_jump", &"climb", &"wall_turn", &"cling", &"drop", &"land", &"stun", &"death"]:
		assert_true(giant.has_anim(clip), clip)


func test_every_attack_warns_first() -> void:
	var giant := await _giant(Vector3.ZERO)
	for broken: bool in [false, true]:
		giant.broken = broken
		for attack: GiantAttack in giant.attacks:
			if attack.phase != GiantAttack.Phase.ANY and (attack.phase == GiantAttack.Phase.BROKEN) != broken:
				continue
			giant.use_attack(attack)
			assert_gt(giant.attack_hit_start, 0.6, "%s broken %s" % [attack.resource_path.get_file(), broken])


func test_it_hits_a_player_pressed_against_it(side: float = use_parameters([0.0, 90.0, 180.0])) -> void:
	var hero := _hero(Vector3(0, 0.05, 0))
	var giant := await _giant(Vector3(0, 0, 1.15))
	giant.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	giant.rotation.y = deg_to_rad(side)
	hero.stats.set_current(100.0, 100.0)
	assert_true(await wait_until(func() -> bool: return _hits > 0, 8.0), "hit from %d degrees" % side)


func test_sweep_can_be_jumped_and_misses_behind() -> void:
	var giant := await _giant(Vector3.ZERO)
	giant.use_attack(SWEEP)
	var top: float = SWEEP.hit_bottom + SWEEP.hit_height
	assert_lt(top, 0.6)
	var shape := SWEEP.make_shape() as ConvexPolygonShape3D
	for point in shape.points:
		assert_lt(point.z, 0.001, "nothing behind it")


func test_the_marker_shows_half_a_disc_for_the_sweep() -> void:
	var giant := await _giant(Vector3.ZERO)
	giant.marker.show_attack(SWEEP)
	var image := giant.marker._base.texture_albedo.get_image()
	assert_gt(image.get_pixel(128, 53).a, 0.1, "ahead")
	assert_eq(image.get_pixel(128, 203).a, 0.0, "behind")
	giant.marker.show_attack(SLAM)
	assert_gt(giant.marker._base.texture_albedo.get_image().get_pixel(128, 203).a, 0.1, "the slam goes all round")


func test_claws_strike_twice() -> void:
	var hero := _hero(Vector3(0, 0.05, -2.0))
	var giant := await _giant(Vector3.ZERO)
	await wait_physics_frames(10)
	hero.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_hits = 0
	_hold(giant, CLAWS)
	await wait_seconds(1.05)
	assert_eq(_hits, 1)
	hero.hurtbox.spare(0.0)
	await wait_seconds(0.55)
	assert_eq(_hits, 2)


func test_double_whip_aims_each_lash() -> void:
	var giant := await _giant(Vector3.ZERO)
	giant.broken = true
	giant.use_attack(DOUBLE)
	giant.turn_hitbox(DOUBLE.angle(0))
	assert_lt(giant.hitbox_shape.position.x, -0.5, "first to its left")
	giant.turn_hitbox(DOUBLE.angle(1))
	assert_gt(giant.hitbox_shape.position.x, 0.5)
	giant.use_attack(SLAM)
	assert_almost_eq(giant.hitbox_shape.position.x, 0.0, 0.001, "straight again")
	assert_eq(DOUBLE.windows(1.0).size(), 2)


func test_the_tub_breaks_in_the_last_phase_and_comes_back() -> void:
	var hero := _hero(Vector3(0, 0.05, -5))
	var giant := await _giant(Vector3.ZERO)
	await wait_physics_frames(5)
	assert_false(giant.wants_break())
	hero.stats.set_current(100.0, 100.0)
	giant.phase = 2
	giant.stats.set_current(giant.phase_three_health, 0.0)
	giant.state_machine.change_state(&"Chase")
	assert_true(await wait_until(func() -> bool: return _state(giant) == &"Break", 4.0))
	hero.global_position = PARKED
	await wait_seconds(0.8)
	assert_false(giant.broken)
	assert_true(await wait_until(func() -> bool: return giant.broken, 2.0))
	assert_gt(giant.attack_rate(), 1.0, "faster")
	giant.state_machine.change_state(&"Idle")
	assert_false((giant._pieces[0] as Node3D).visible)
	var phases := giant.attacks.filter(func(a: GiantAttack) -> bool: return a.phase == GiantAttack.Phase.BROKEN)
	assert_gt(phases.size(), 1)
	giant.reset_fight()
	assert_false(giant.broken)
	assert_true((giant._pieces[0] as Node3D).visible)
	assert_eq(giant.stats.current_health, giant.stats.get_stat(StatNames.MAX_HEALTH))


func test_it_climbs_and_drops_on_the_player() -> void:
	var hero := _hero(Vector3(0, 0.05, 4))
	var giant := await _giant(Vector3.ZERO)
	var wall := Node3D.new()
	wall.position = Vector3(0, 0, -7)
	_root.add_child(wall)
	giant.walls.assign([wall])
	giant._risen = true
	giant.climb_height = 1.8
	await wait_physics_frames(3)
	hero.stats.set_current(100.0, 100.0)
	giant.spit_damage = 0.0
	giant.state_machine.change_state(&"Wall")
	assert_true(await wait_until(func() -> bool: return giant.global_position.y > giant.climb_height - 0.1, 5.0), "up the wall")
	assert_almost_eq(giant.global_position.z, -5.8, 0.2)
	assert_true(await wait_until(func() -> bool: return giant.marker.is_showing(), 5.0), "warns where it comes down")
	assert_true(await wait_until(func() -> bool: return _hits > 0, 3.0), "lands on a player who stands still")
	await wait_physics_frames(10)
	assert_lt(giant.global_position.y, 0.2)
	assert_false(hero in giant.get_collision_exceptions())


func test_it_never_drops_outside_the_arena() -> void:
	var giant := await _giant(Vector3.ZERO)
	var spot := giant.inside_arena(Vector3(40, 0, 0))
	assert_almost_eq(spot.x, giant.arena_reach, 0.01)


func test_slime_flies_only_while_the_tongue_strikes() -> void:
	var giant := await _giant(Vector3.ZERO)
	_hero(Vector3(0, 0.05, -5))
	_hold(giant, SWEEP)
	await wait_physics_frames(10)
	assert_false(giant._slime.emitting)
	assert_true(await wait_until(func() -> bool: return giant._slime.emitting, 2.0))
	assert_true(await wait_until(func() -> bool: return not giant._slime.emitting, 1.0))


func test_asleep_it_is_only_a_tub() -> void:
	_hero(Vector3(0, 0.05, -4))
	Missions.load_state({"active": []})
	var giant := GIANT.instantiate() as AkanameGiant
	_root.add_child(giant)
	await wait_seconds(0.5)
	assert_eq(_state(giant), &"Idle")
	assert_true(giant.hurtbox.ignores_hits)
	assert_true(giant.body_shape.disabled, "only the tub is solid")
	assert_false(giant.tub_shape.disabled)
	assert_almost_eq(giant.global_position.y, 0.0, 0.02, "rests on the floor")
	assert_lt(giant.tub_shape.global_position.distance_to(giant.pose.tub_now.origin), 0.02, "around the tub")


func test_it_is_gone_once_the_quest_is_done() -> void:
	Missions.load_state({"active": [], "done": ["foul_water"]})
	Missions._popups.clear()
	var giant := GIANT.instantiate() as AkanameGiant
	_root.add_child(giant)
	await wait_process_frames(3)
	assert_false(is_instance_valid(giant))
	giant = null
