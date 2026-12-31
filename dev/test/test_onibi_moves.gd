extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const SPIRIT := preload("res://assets/cave/onibi.tscn")

var _root: Node3D
var _player: Player


func before_each() -> void:
	seed(4)
	await wait_physics_frames(2)
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(120, 1, 120)
	body.add_child(shape)
	body.position.y = -0.5
	_root.add_child(body)
	_player = PLAYER.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)


func _spawn(at: Vector3) -> Prowler:
	var onibi: Prowler = ONIBI.instantiate()
	onibi.position = at
	_root.add_child(onibi)
	return onibi


func _state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name


func _speed(enemy: Enemy) -> float:
	return Vector2(enemy.velocity.x, enemy.velocity.z).length()


func _tick() -> void:
	_player.stats.set_current(9999.0, 9999.0)
	await get_tree().physics_frame


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await _tick()
	return cond.call()


func test_it_never_stops_drifting() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	await wait_physics_frames(40)
	var still := 0
	var shots := 0
	var last := &""
	for i in 420:
		await _tick()
		still += 1 if _speed(onibi) < 0.3 else 0
		shots += 1 if _state(onibi) == &"Attack" and last != &"Attack" else 0
		last = _state(onibi)
	assert_gte(shots, 2, "it kept shooting")
	assert_lt(still, 30, "and kept moving, shots included")
	assert_between(onibi.distance_to_player(), 5.0, 10.5, "at its distance")


func test_two_never_wind_up_together() -> void:
	var pair: Array[Prowler] = [_spawn(Vector3(-1, 0, -7.5)), _spawn(Vector3(1, 0, -7.5))]
	await wait_physics_frames(5)
	var both := 0
	var shot := {}
	for i in 600:
		await _tick()
		both += 1 if pair[0].busy and pair[1].busy else 0
		for onibi in pair:
			if onibi.busy:
				shot[onibi] = true
	assert_eq(shot.size(), 2, "both shot")
	assert_eq(both, 0)


func test_it_slips_aside_from_a_swing_then_can_be_hit() -> void:
	var onibi := _spawn(Vector3(0, 0, -2))
	onibi.set(&"dodge_chance", 1.0)
	await wait_physics_frames(5)
	onibi.set(&"reload_left", 9.0)
	onibi.state_machine.change_state(&"Chase")
	var before := onibi.global_position
	_player.state_machine.change_state(&"Attack")
	await wait_physics_frames(24)
	gut.p("dodged %.2f m" % before.distance_to(onibi.global_position))
	assert_gt(before.distance_to(onibi.global_position), 1.4, "slipped aside")
	assert_gt(absf(onibi.global_position.x), 1.0, "sideways")
	assert_true(await _until(func() -> bool: return _player.state_machine.current_state.name != &"Attack", 2.0))
	_player.global_position = onibi.global_position + Vector3(0, 0, 2)
	await wait_physics_frames(3)
	before = onibi.global_position
	_player.state_machine.change_state(&"Attack")
	await wait_physics_frames(20)
	gut.p("then moved %.2f m" % before.distance_to(onibi.global_position))
	assert_lt(before.distance_to(onibi.global_position), 0.8, "not twice in a row")


func test_after_a_shot_it_does_not_run() -> void:
	var onibi := _spawn(Vector3(0, 0, -2.5))
	await wait_physics_frames(5)
	onibi.state_machine.change_state(&"Attack")
	assert_true(await _until(func() -> bool: return float(onibi.get(&"reload_left")) > 0.0, 2.0), "shot")
	var gap := onibi.distance_to_player()
	assert_true(await _until(func() -> bool: return _state(onibi) == &"Chase", 1.0))
	await wait_physics_frames(80)
	assert_gt(float(onibi.get(&"reload_left")), 0.0, "still spent")
	assert_lt(onibi.distance_to_player(), gap + 0.8, "stays in reach")
	assert_true(await _until(func() -> bool: return onibi.distance_to_player() > gap + 1.5, 3.0), "then backs away")


func test_a_broken_off_shot_costs_no_reload() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	await wait_physics_frames(5)
	onibi.state_machine.change_state(&"Attack")
	await wait_physics_frames(10)
	onibi.hurtbox.take_hit(1.0, _player.global_position)
	assert_eq(_state(onibi), &"Hurt")
	assert_lte(float(onibi.get(&"reload_left")), 0.0)
	assert_false(onibi.busy, "its turn is free again")


func _balls() -> Array:
	return _root.get_children().filter(func(node: Node) -> bool: return node is HitboxComponent)


func _shot(onibi: Prowler, count: int, walking: Vector3) -> Array:
	onibi.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for ball: Node in _balls():
		ball.free()
	onibi.call(&"pick_shot")
	onibi.set(&"volley", count)
	onibi.set(&"_error", 0.0)
	onibi.set(&"_drift", walking)
	onibi.call(&"shoot")
	return _balls()


func _passes(ball: Node3D, spot: Vector3) -> float:
	var way := (ball.get(&"_velocity") as Vector3) * Vector3(1, 0, 1)
	var to := (spot - ball.global_position) * Vector3(1, 0, 1)
	return (to - way.normalized() * to.dot(way.normalized())).length()


func test_a_fireball_is_faster_than_the_player_but_leaves_time_to_react() -> void:
	for gap: float in [4.0, 6.0, 7.5, 10.0]:
		var onibi := _spawn(Vector3(0, 0, -gap))
		await wait_physics_frames(2)
		var speed := (_shot(onibi, 1, Vector3.ZERO)[0].get(&"_velocity") as Vector3).length()
		assert_gt(speed, _player.run_speed(), "%.1f m: cannot be outrun" % gap)
		assert_gte(gap / speed, 0.5, "%.1f m: half a second of flight" % gap)
		onibi.free()


func test_a_volley_covers_stopping_and_walking_on_and_leaves_gaps() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	await wait_physics_frames(2)
	for side: float in [-3.0, 3.0]:
		onibi.set(&"ahead_chance", 1.0)
		var walking := Vector3(side, 0, 0)
		onibi.set(&"_volley_side", 1.0)
		var balls := _shot(onibi, 3, walking)
		assert_eq(balls.size(), 3)
		var flight := 7.5 / (balls[0].get(&"_velocity") as Vector3).length()
		var closest := func(spot: Vector3) -> float: return balls.map(func(ball: Node3D) -> float: return _passes(ball, spot)).min()
		assert_lt(closest.call(_player.global_position), 0.3, "hits him if he stops")
		assert_lt(closest.call(_player.global_position + walking * flight), 0.6, "or walks on")
		assert_gt(closest.call(_player.global_position + Vector3(1.1, 0, 0)), 0.7, "a step aside fits between")
		assert_gt(closest.call(_player.global_position - Vector3(1.1, 0, 0)), 0.7)


func test_single_shots_mix_him_and_ahead_of_him() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	await wait_physics_frames(2)
	var at_him := 0
	var ahead := 0
	for i in 60:
		var ball: Node3D = _shot(onibi, 1, Vector3(3, 0, 0))[0]
		at_him += 1 if _passes(ball, _player.global_position) < 0.6 else 0
		ahead += 1 if _passes(ball, _player.global_position + Vector3(2.1, 0, 0)) < 0.75 else 0
	gut.p("at him %d, ahead %d of 60" % [at_him, ahead])
	assert_gt(at_him, 15)
	assert_gt(ahead, 15)


func test_small_flames_warn_how_many_balls_come() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	await wait_physics_frames(2)
	onibi.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var look: Node = onibi.get(&"_look")
	var helpers: Array = look.get(&"_helpers")
	for count: int in [1, 2, 3]:
		onibi.set(&"volley", count)
		onibi.call(&"set_windup", 0.5)
		assert_eq(helpers.filter(func(node: Node3D) -> bool: return node.visible).size(), count - 1)
	onibi.call(&"set_windup", 0.0)
	assert_false(helpers.any(func(node: Node3D) -> bool: return node.visible))


func test_the_aim_is_set_before_the_shot() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	onibi.set(&"volley_weights", Vector3.RIGHT)
	onibi.set(&"aim_error", 0.0)
	await wait_physics_frames(5)
	onibi.state_machine.change_state(&"Attack")
	var before := _player.global_position
	assert_true(await _until(func() -> bool: return onibi.call(&"has_aim"), 1.0))
	_player.global_position.x += 1.5
	assert_true(await _until(func() -> bool: return not _balls().is_empty(), 0.5))
	assert_lt(_passes(_balls()[0], before), 0.3, "a late step beats it")


func test_the_flame_trails_its_body_and_stays_near() -> void:
	var onibi := _spawn(Vector3(0, 0, -7.5))
	var flame := onibi.get_node(^"Flame") as Node3D
	var rest := flame.position
	onibi.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 30:
		onibi.global_position.x += 0.12
		await get_tree().process_frame
		assert_lte((flame.position - rest).length(), 0.46, "keeps up with a dash")
	var low := INF
	var high := -INF
	var side := 0.0
	for i in 240:
		await get_tree().process_frame
		var off := flame.position - rest
		low = minf(low, off.y)
		high = maxf(high, off.y)
		side = maxf(side, Vector2(off.x, off.z).length())
	assert_gt(side, 0.1, "swirls, not only up and down")
	assert_gt(high - low, 0.05)


func test_the_gentle_spirits_drift_in_place() -> void:
	var spirits: Array[Node3D] = []
	for i in 2:
		var spirit := SPIRIT.instantiate() as Node3D
		spirit.position = Vector3(i * 3.0, 0, -4)
		_root.add_child(spirit)
		spirits.append(spirit)
	var model := spirits[0].get_node(^"Model") as Node3D
	var rest := Vector3(0, 1.2, 0)
	var farthest := 0.0
	var path := 0.0
	var last := model.position
	for i in 240:
		await get_tree().process_frame
		farthest = maxf(farthest, model.position.distance_to(rest))
		path += last.distance_to(model.position)
		last = model.position
	assert_gt(path, 0.1, "drifts")
	assert_lt(farthest, 0.4, "never leaves its place, or its cage")
	assert_eq((spirits[0].get_node(^"Body") as Node3D).position, Vector3(0, 1.35, 0), "its body stays")
	var looks := spirits.map(func(spirit: Node3D) -> Material:
		return (spirit.get_node(^"Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0))
	assert_same(looks[0], looks[1], "one material for all")
	assert_true(looks[0] is ShaderMaterial)
