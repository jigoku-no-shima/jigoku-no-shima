extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const LUNGE := preload("res://characters/enemies/gaki/gaki_lunge.tres")
const GRAB := preload("res://characters/enemies/gaki/gaki_grab.tres")
const BITE := preload("res://characters/enemies/gaki/gaki_bite.tres")
const RAKE := preload("res://characters/enemies/gaki/gaki_rake.tres")
const STEP := 1.0 / 60.0

var _root: Node3D
var _player: Player
var _hits: Array[float]
var _balance: int


func before_all() -> void:
	_balance = Money.balance


func after_all() -> void:
	Money.set_balance(_balance)


func before_each() -> void:
	seed(5)
	_hits = []
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(80, 1, 80)
	body.add_child(shape)
	body.position.y = -0.5
	_root.add_child(body)
	_player = PLAYER.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	_player.hurtbox.hit_received.connect(func(damage: float) -> void: _hits.append(damage))


func after_each() -> void:
	Input.action_release(&"forward")


func _spawn(at: Vector3) -> Prowler:
	var enemy: Prowler = GAKI.instantiate()
	enemy.position = at + Vector3.UP * 0.02
	enemy.aggro_range = 0.0
	_root.add_child(enemy)
	return enemy


func _state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name


func _elapsed(enemy: Enemy) -> float:
	return enemy.state_machine.current_state.get(&"_elapsed")


func _start(enemy: Prowler, attack: EnemyAttack) -> void:
	await wait_physics_frames(5)
	assert_eq(_state(enemy), &"Idle", "nothing started on its own")
	enemy.aggro_range = 30.0
	enemy.rotation.y = 0.0
	enemy.use_attack(attack)
	enemy.state_machine.change_state(&"Attack")


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds / STEP):
		if cond.call():
			return true
		_player.stats.set_current(9999.0, 9999.0)
		await get_tree().physics_frame
	return cond.call()


func _is_in(enemy: Enemy, state: StringName) -> bool:
	return _state(enemy) == state


func _grabbed() -> Prowler:
	var enemy := _spawn(Vector3(0, 0, 1.7))
	await _start(enemy, GRAB)
	assert_true(await _until(_is_in.bind(enemy, &"Feed"), 1.5), "caught")
	assert_eq(_hits, [GRAB.damage] as Array[float], "the grab itself hurts little")
	return enemy


func test_a_grab_holds_then_bites_once() -> void:
	var enemy := await _grabbed()
	var held := 0.0
	var farthest := 0.0
	while _hits.size() == 1 and held < 3.0:
		_player.stats.set_current(9999.0, 9999.0)
		await get_tree().physics_frame
		held += STEP
		farthest = maxf(farthest, enemy.horizontal_distance_to(_player.global_position))
	assert_eq(_hits.size(), 2)
	assert_between(held, 0.7, 1.0, "time to break free, and never a long hold")
	gut.p("held at %.2f m" % enemy.horizontal_distance_to(_player.global_position))
	assert_lt(farthest, 1.5, "held close")
	assert_lt(enemy.horizontal_distance_to(_player.global_position), 1.25, "at its mouth")
	assert_true(await _until(_is_in.bind(enemy, &"Chase"), 1.5), "lets go")
	assert_eq(_hits.size(), 2)


func test_walking_away_breaks_the_grab() -> void:
	var enemy := await _grabbed()
	_player.spring_arm_pivot.global_rotation.y = 0.0
	Input.action_press(&"forward")
	await get_tree().physics_frame
	assert_gt(_player.get_move_direction().dot(-enemy.global_basis.z), 0.9, "away from it")
	var farthest := 0.0
	for i in 60:
		if not _is_in(enemy, &"Feed"):
			break
		await get_tree().physics_frame
		farthest = maxf(farthest, enemy.horizontal_distance_to(_player.global_position))
	assert_lt(farthest, 1.5, "held close while he pulls")
	assert_eq(_state(enemy), &"Hurt", "torn loose")
	assert_true(await _until(func() -> bool: return enemy.horizontal_distance_to(_player.global_position) > 2.0, 1.5), "free to go")
	assert_eq(_hits.size(), 1, "no bite")


func test_walking_into_it_does_not() -> void:
	var enemy := await _grabbed()
	_player.spring_arm_pivot.global_rotation.y = PI
	Input.action_press(&"forward")
	assert_true(await _until(func() -> bool: return _hits.size() == 2, 1.2), "bitten")
	assert_eq(_state(enemy), &"Feed")


func test_a_hit_breaks_the_grab() -> void:
	var enemy := await _grabbed()
	enemy.hurtbox.take_hit(1.0, _player.global_position)
	assert_eq(_state(enemy), &"Hurt")
	await wait_physics_frames(70)
	assert_eq(_hits.size(), 1, "no bite")


func test_a_blocked_grab_holds_nobody() -> void:
	var enemy := _spawn(Vector3(0, 0, 1.7))
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await _start(enemy, GRAB)
	_player.set_blocking(true)
	assert_true(await _until(func() -> bool: return not _hits.is_empty(), 1.5), "it reached the guard")
	assert_lt(_hits[0], GRAB.damage)
	await wait_physics_frames(3)
	assert_eq(_state(enemy), &"Attack", "no hold")


func test_killed_as_its_grab_lands_it_stays_dead() -> void:
	var enemy := _spawn(Vector3(0, 0, 1.7))
	await _start(enemy, GRAB)
	enemy.update_target()
	enemy.hurtbox.take_hit(1000.0, _player.global_position)
	assert_true(enemy.call(&"can_hold", _player), "in reach")
	enemy.hitbox.last_hit = _player.hurtbox
	enemy.hitbox.hit_landed.emit(Vector3.FORWARD, false)
	assert_eq(_state(enemy), &"Dead")


func test_every_attack_warns_then_lands(attack: EnemyAttack = use_parameters([LUNGE, GRAB, BITE, RAKE])) -> void:
	var enemy := _spawn(Vector3(0, 0, maxf(attack.max_distance * 0.75, 1.2)))
	var energy := (enemy.get(&"belly_light") as Light3D).light_energy
	await _start(enemy, attack)
	assert_true(await _until(func() -> bool: return _elapsed(enemy) > attack.hit_start - 0.05, 1.5))
	assert_eq(_hits.size(), 0)
	assert_gt(float(enemy.eyes.get_instance_shader_parameter(&"flare")), 0.85, "belly and throat glow")
	assert_gt((enemy.get(&"belly_light") as Light3D).light_energy, energy * 5.0)
	assert_true(await _until(func() -> bool: return not _hits.is_empty(), 0.6), "landed")
	assert_gte(attack.hit_start, 0.5, "half a second to react")
	assert_true(await _until(_is_in.bind(enemy, &"Chase"), 3.0))
	assert_eq(float(enemy.eyes.get_instance_shader_parameter(&"flare")), 0.0)
	assert_almost_eq((enemy.get(&"belly_light") as Light3D).light_energy, energy, 0.001)


func test_a_late_sidestep_beats_the_lunge() -> void:
	var enemy := _spawn(Vector3(0, 0, 3.4))
	await _start(enemy, LUNGE)
	assert_true(await _until(func() -> bool: return _elapsed(enemy) > 0.45, 1.0))
	_player.global_position.x += 1.2
	assert_true(await _until(_is_in.bind(enemy, &"Chase"), 3.0))
	assert_eq(_hits.size(), 0)


func test_a_hit_does_not_stop_a_lunge_but_stops_a_bite() -> void:
	for attack: EnemyAttack in [LUNGE, BITE]:
		var enemy := _spawn(Vector3(0, 0, 8))
		await _start(enemy, attack)
		await wait_physics_frames(6)
		enemy.hurtbox.take_hit(1.0, _player.global_position)
		assert_eq(_state(enemy), &"Attack" if attack == LUNGE else &"Hurt", attack.anim)
		enemy.free()


func test_three_come_from_three_sides_one_at_a_time() -> void:
	var pack: Array[Prowler] = []
	for i in 3:
		pack.append(_spawn(Vector3(i - 1.0, 0, 5)))
	await wait_physics_frames(5)
	for enemy in pack:
		enemy.aggro_range = 30.0
		enemy.leash_distance = 60.0
		enemy.state_machine.change_state(&"Chase")
	var struck := {}
	var crowded := 0
	var apart := 0.0
	for i in 60 * 16:
		_player.stats.set_current(9999.0, 9999.0)
		await get_tree().physics_frame
		var now := pack.filter(func(enemy: Prowler) -> bool: return enemy.is_striking() or _is_in(enemy, &"Feed") and _elapsed(enemy) < 0.8)
		crowded += 1 if now.size() > 1 else 0
		for enemy: Prowler in now:
			struck[enemy] = true
		var ways := pack.map(func(enemy: Prowler) -> Vector3: return (enemy.global_position - _player.global_position) * Vector3(1, 0, 1))
		apart += rad_to_deg(ways[0].angle_to(ways[1]) + ways[1].angle_to(ways[2]) + ways[0].angle_to(ways[2])) / 3.0 / (60 * 16)
	assert_eq(struck.size(), 3, "all attacked")
	assert_eq(crowded, 0, "never two at once")
	gut.p("%.0f degrees apart on average" % apart)
	assert_gt(apart, 60.0, "spread out")


func test_the_glow_dies_with_it() -> void:
	var enemy := _spawn(Vector3(0, 0, 3))
	await wait_physics_frames(5)
	enemy.hurtbox.take_hit(1000.0, _player.global_position)
	await wait_seconds(enemy.death_pop_delay * 0.8)
	assert_eq(_state(enemy), &"Dead")
	assert_eq(float(enemy.eyes.get_instance_shader_parameter(&"flare")), -1.0)
	assert_almost_eq((enemy.get(&"belly_light") as Light3D).light_energy, 0.0, 0.001)


func test_every_clip_the_code_plays_exists() -> void:
	var enemy := _spawn(Vector3(0, 0, 20))
	for anim: StringName in [&"idle", &"walk", &"run", &"hurt", &"stun", &"alert", &"gnaw", enemy.death_anim, enemy.dash_anim, enemy.prowl_left, enemy.prowl_right]:
		assert_true(enemy.has_anim(anim), String(anim))
	for anim: StringName in [&"idle", &"walk", &"run", &"stun", enemy.prowl_left, enemy.prowl_right]:
		assert_eq(enemy.anim_player.get_animation(anim).loop_mode, Animation.LOOP_LINEAR, "%s loops" % anim)
	var skin := enemy.eyes.mesh.surface_get_material(0) as ShaderMaterial
	assert_not_null(skin, "the glowing skin is in use")
	assert_eq(enemy.eyes.mesh.get_surface_count(), 1, "one draw for the whole body")
	assert_true(enemy.eyes.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR > 0, "its colours and glow are in the vertices")
