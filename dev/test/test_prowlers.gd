extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER := preload("res://characters/player/character_1.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const SAMISHI := preload("res://characters/enemies/samishi/samishi.tscn")
const WHIP := preload("res://characters/enemies/akaname/akaname_whip.tres")
const LUNGE := preload("res://characters/enemies/akaname/akaname_lunge.tres")
const LICK := preload("res://characters/enemies/akaname/akaname_lick.tres")
const SWIPES := preload("res://characters/enemies/samishi/samishi_swipes.tres")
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


func _spawn(scene: PackedScene, at: Vector3) -> Prowler:
	var enemy: Prowler = scene.instantiate()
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


func _chase(enemy: Prowler) -> void:
	enemy.aggro_range = 30.0
	enemy.leash_distance = 60.0
	enemy.state_machine.change_state(&"Chase")


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds / STEP):
		if cond.call():
			return true
		_player.stats.set_current(9999.0, 9999.0)
		await get_tree().physics_frame
	return cond.call()


func _is_over(enemy: Enemy) -> bool:
	return _state(enemy) != &"Attack"


func _speed(enemy: Enemy) -> float:
	return Vector2(enemy.velocity.x, enemy.velocity.z).length()


func test_the_whip_warns_then_hits_from_afar() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await _start(enemy, WHIP)
	assert_true(await _until(func() -> bool: return not _hits.is_empty(), 2.0), "hit at 3.4 m")
	assert_gte(_elapsed(enemy), 0.75, "with time to see it coming")
	assert_eq(_hits, [WHIP.damage] as Array[float], "once")


func test_a_sidestep_after_the_aim_locks_beats_the_whip() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await _start(enemy, WHIP)
	assert_true(await _until(func() -> bool: return _elapsed(enemy) > 0.55, 1.0), "coiled")
	_player.global_position.x += 0.9
	assert_true(await _until(_is_over.bind(enemy), 3.0), "attack ended")
	assert_eq(_hits.size(), 0, "0.9 m to the side is safe")


func test_a_missed_whip_leaves_a_longer_opening() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await _start(enemy, WHIP)
	var time := [0.0, 0.0]
	for i in 2:
		if i == 1:
			_player.global_position.x += 6.0
			enemy.rotation.y = 0.0
			enemy.use_attack(WHIP)
			enemy.state_machine.change_state(&"Attack")
			await get_tree().physics_frame
			_player.global_position.x = 6.0
		while not _is_over(enemy):
			time[i] = _elapsed(enemy)
			_player.stats.set_current(9999.0, 9999.0)
			await get_tree().physics_frame
	assert_eq(_hits.size(), 1, "the first landed, the second missed")
	assert_gt(time[1], time[0] + 0.3, "stays longer after a miss")
	assert_gt(time[1] - WHIP.hit_end, 0.9, "long enough to walk up and strike")


func test_the_hit_lies_on_the_tongue() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	_player.global_position.x = 20.0
	await _start(enemy, WHIP)
	enemy.rotation.y = 0.0
	_player.global_position = Vector3(0, 0.05, 20)
	assert_true(await _until(func() -> bool: return _elapsed(enemy) > WHIP.hit_start + 0.1, 2.0), "striking")
	assert_true(enemy.hitbox.monitoring)
	assert_true((enemy.get_node(^"HitboxComponent/CollisionShape3D") as CollisionShape3D).disabled, "no box in front")
	var skeleton: Skeleton3D = enemy.get_node(^"akaname").find_children("*", "Skeleton3D", true, false)[0]
	var spots: Array[Vector3] = []
	for bone in enemy.tongue.bones:
		spots.append(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	assert_gt(spots[0].distance_to(spots[-1]), 2.0, "the tongue is out")
	var live := 0
	for shape in enemy.hitbox.get_children():
		if shape is CollisionShape3D and not shape.disabled:
			live += 1
			var off := INF
			for i in spots.size() - 1:
				off = minf(off, Geometry3D.get_closest_point_to_segment(shape.global_position, spots[i], spots[i + 1]).distance_to(shape.global_position))
			assert_lt(off, 0.3, "%s is on the tongue" % shape.name)
	assert_eq(live, enemy.tongue.bones.size() - 1)


func test_a_hit_ends_the_whip_and_its_shapes() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await _start(enemy, WHIP)
	assert_true(await _until(func() -> bool: return enemy.hitbox.monitoring, 2.0), "striking")
	enemy.hurtbox.take_hit(1.0, _player.global_position)
	await wait_physics_frames(2)
	assert_eq(_state(enemy), &"Hurt")
	assert_false(enemy.hitbox.monitoring)
	assert_false(enemy.tongue.active)
	assert_false(enemy.holds_turn() and enemy.busy, "gave its turn away")


func test_the_head_can_be_hit() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await _start(enemy, LUNGE)
	await wait_physics_frames(12)
	var skeleton: Skeleton3D = enemy.get_node(^"akaname").find_children("*", "Skeleton3D", true, false)[0]
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")) * Vector3(0, 0.3, 0)
	assert_gt(enemy.horizontal_distance_to(head), 0.6, "the head sticks out of the body's shape")
	var query := PhysicsPointQueryParameters3D.new()
	query.position = head
	query.collision_mask = 4
	query.collide_with_areas = true
	var found := _root.get_world_3d().direct_space_state.intersect_point(query)
	assert_eq(found.size(), 1)
	assert_eq(found[0]["collider"], enemy.hurtbox)


func test_it_keeps_moving_between_attacks(scene: PackedScene = use_parameters([AKANAME, SAMISHI])) -> void:
	var enemy := _spawn(scene, Vector3(0, 0, 3.0))
	await wait_physics_frames(5)
	enemy.prowl_time = Vector2(9.0, 9.0)
	_chase(enemy)
	var moving := 0
	var start := enemy.global_position
	var spread := 0.0
	await wait_physics_frames(20)
	for i in 120:
		await get_tree().physics_frame
		assert_eq(_state(enemy), &"Chase")
		moving += 1 if _speed(enemy) > 0.5 else 0
		spread = maxf(spread, start.distance_to(enemy.global_position))
	assert_gte(moving, 115, "never stands")
	assert_gt(spread, 1.5, "goes somewhere")
	assert_between(enemy.horizontal_distance_to(_player.global_position), 2.0, 4.0, "round the player")


func test_a_wall_turns_it_round_beside_a_mate() -> void:
	var pack: Array[Prowler] = [_spawn(AKANAME, Vector3(0, 0, 3)), _spawn(AKANAME, Vector3(-2, 0, 2.4))]
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1, 3, 20)
	wall.add_child(shape)
	wall.position = Vector3(1.3, 1.5, 0)
	_root.add_child(wall)
	await wait_physics_frames(5)
	for enemy in pack:
		enemy.prowl_time = Vector2(9.0, 9.0)
		_chase(enemy)
	assert_ne(pack[0].mate_turn(_player.global_position), 0.0, "wants to get away from the other")
	var still := 0
	var longest := 0
	for i in 180:
		await get_tree().physics_frame
		still = still + 1 if _speed(pack[0]) < 0.3 else 0
		longest = maxi(longest, still)
	assert_lt(longest, 30, "never stuck at the wall")


func test_a_mate_never_pushes_it_in_front_of_the_camera() -> void:
	_player.camera.make_current()
	await wait_physics_frames(5)
	var eye := ((_player.camera.global_position - _player.global_position) * Vector3(1, 0, 1)).normalized()
	var enemy := _spawn(AKANAME, eye.rotated(Vector3.UP, deg_to_rad(80.0)) * 3.0)
	var mate := _spawn(AKANAME, eye.rotated(Vector3.UP, deg_to_rad(130.0)) * 3.0)
	await wait_physics_frames(5)
	for one: Prowler in [enemy, mate]:
		one.prowl_time = Vector2(9.0, 9.0)
		_chase(one)
	mate.prowl_speed = 0.0
	assert_lt(enemy.mate_turn(_player.global_position), 0.0, "the other pushes it toward the camera")
	var closest := 180.0
	for i in 200:
		await get_tree().physics_frame
		closest = minf(closest, rad_to_deg(eye.angle_to((enemy.global_position - _player.global_position) * Vector3(1, 0, 1))))
	assert_gt(closest, 45.0, "it never stands between the camera and the player")


func test_the_lunge_comes_from_the_side() -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 3.4))
	await wait_physics_frames(5)
	enemy.attacks = [LUNGE]
	enemy.prowl_time = Vector2.ZERO
	var before := enemy.global_position - _player.global_position
	_chase(enemy)
	assert_true(await _until(func() -> bool: return _state(enemy) == &"Attack", 3.0), "lunged")
	assert_gt(rad_to_deg((before * Vector3(1, 0, 1)).angle_to((enemy.global_position - _player.global_position) * Vector3(1, 0, 1))), 45.0)
	assert_true(await _until(func() -> bool: return not _hits.is_empty(), 1.5), "and landed")
	assert_true(await _until(_is_over.bind(enemy), 2.0))
	assert_gt(enemy.horizontal_distance_to(_player.global_position), 1.0, "stops before running him over")


func test_two_take_turns_from_two_sides(scene: PackedScene = use_parameters([AKANAME, SAMISHI])) -> void:
	var pack: Array[Prowler] = [_spawn(scene, Vector3(-0.8, 0, 5)), _spawn(scene, Vector3(0.8, 0, 5))]
	await wait_physics_frames(5)
	for enemy in pack:
		_chase(enemy)
	var struck := {}
	var both := 0
	var angle := 0.0
	for i in 60 * 14:
		_player.stats.set_current(9999.0, 9999.0)
		await get_tree().physics_frame
		var now := pack.filter(func(enemy: Prowler) -> bool: return enemy.is_striking())
		both += 1 if now.size() == 2 else 0
		for enemy: Prowler in now:
			struck[enemy] = true
		var a := (pack[0].global_position - _player.global_position) * Vector3(1, 0, 1)
		var b := (pack[1].global_position - _player.global_position) * Vector3(1, 0, 1)
		angle = maxf(angle, rad_to_deg(a.angle_to(b)))
	assert_eq(struck.size(), 2, "both attacked")
	assert_eq(both, 0, "never at once")
	assert_gt(angle, 80.0, "from two sides")


func test_samishi_warns_before_the_swipes() -> void:
	var enemy := _spawn(SAMISHI, Vector3(0, 0, 1.4))
	await _start(enemy, SWIPES)
	assert_true(await _until(func() -> bool: return not _hits.is_empty(), 2.0), "hit")
	assert_gte(_elapsed(enemy), 0.45)


func test_samishi_moves_on_after_the_swipes_and_can_be_hit() -> void:
	var enemy := _spawn(SAMISHI, Vector3(0, 0, 1.4))
	await _start(enemy, SWIPES)
	assert_true(await _until(func() -> bool: return enemy.hitbox.monitoring, 1.0), "swinging")
	enemy.hurtbox.take_hit(1.0, _player.global_position)
	assert_eq(_state(enemy), &"Attack", "a swing under way is not stopped")
	assert_true(await _until(_is_over.bind(enemy), 2.0))
	var still := 0
	for i in 60:
		await get_tree().physics_frame
		assert_eq(_state(enemy), &"Chase", "no attack during the opening")
		still += 1 if i > 12 and _speed(enemy) < 0.5 else 0
	assert_eq(still, 0, "keeps moving")
	enemy.hurtbox.take_hit(1.0, _player.global_position)
	await wait_physics_frames(1)
	assert_eq(_state(enemy), &"Hurt", "a hit in the opening staggers her")


func test_the_warning_glow_goes_out(attack: EnemyAttack = use_parameters([WHIP, LICK])) -> void:
	var enemy := _spawn(AKANAME, Vector3(0, 0, 1.5))
	await _start(enemy, attack)
	await wait_physics_frames(24)
	assert_gt(float(enemy.eyes.get_instance_shader_parameter(&"flare")), 0.3, "eyes light up")
	enemy.state_machine.change_state(&"Stunned")
	await wait_physics_frames(1)
	assert_eq(float(enemy.eyes.get_instance_shader_parameter(&"flare")), 0.0)


func test_every_clip_the_code_plays_exists() -> void:
	for scene: PackedScene in [AKANAME, SAMISHI]:
		var enemy := _spawn(scene, Vector3(0, 0, 20))
		for anim: StringName in [&"idle", &"run", &"hurt", &"stun", enemy.death_anim, enemy.dash_anim, enemy.prowl_left, enemy.prowl_right]:
			assert_true(enemy.has_anim(anim), "%s has %s" % [enemy.name, anim])
		for anim: StringName in [&"idle", &"run", &"stun", enemy.dash_anim, enemy.prowl_left]:
			assert_eq(enemy.anim_player.get_animation(anim).loop_mode, Animation.LOOP_LINEAR, "%s loops" % anim)


func test_all_akaname_share_their_materials() -> void:
	var a := _spawn(AKANAME, Vector3(0, 0, 20)).eyes.mesh
	var b := _spawn(AKANAME, Vector3(3, 0, 20)).eyes.mesh
	for i in a.get_surface_count():
		assert_same(a.surface_get_material(i), b.surface_get_material(i))
	assert_true(range(a.get_surface_count()).any(func(i: int) -> bool: return a.surface_get_material(i) is ShaderMaterial), "wet skin in use")
