extends "res://dev/test/boss_yard.gd"

const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const SAPLING := preload("res://assets/forest/sapling.tscn")
const RootField := preload("res://characters/enemies/cedar/root_field.gd")
const PAUSE := preload("res://menu/pause_menu.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const JUMP_TOP := 1.0

var _player: Player
var _cedar: CedarBoss


func _start(step: int) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(2.5, 0.05, -2.5)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": step}})
	_cedar = await _spawn(CEDAR, Vector3.ZERO)


func _gifts() -> Array:
	return _cedar.get_children().filter(func(node: Node) -> bool: return node is CedarBoss.Gift)


func test_giving_him_the_sap_ends_in_the_fight_and_frees_the_hero() -> void:
	Inventory.add(&"tree_sap", 1)
	await _start(0)
	_cedar.start_dialogue(_player)
	assert_eq(_gifts().size(), 1)
	var gift := _gifts()[0] as CedarBoss.Gift
	assert_false(Dialogue.active, "the jar comes first")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 3.0), "then he speaks of it")
	assert_true(is_instance_valid(gift._jar), "in the hero's hands")
	assert_gt((gift._jar.global_position - _player.global_position).length(), 0.6, "held out")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 1.5)
	assert_true(is_instance_valid(gift._jar) and not gift._taken, "he holds it as long as the text is there")
	assert_eq(_cedar.anim_player.current_animation, &"tend")
	Dialogue._choose(0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gift._time > -0.3, 3.0))
	assert_eq(_cedar.anim_player.current_animation, &"tend", "the hero holds it out first")
	assert_gt((gift._jar.global_position - _player.global_position).length(), 0.6)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gift._taken, 6.0), "he takes it")
	assert_lt(_cedar.to_local(_cedar.look.sap_place()).distance_to(CedarBoss.Gift.JAR_AT), 0.15, "out of the hero's hands, not through the air")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gift._time > CedarBoss.Gift.BITES - 0.06, 6.0))
	assert_lt(_cedar.look.sap_place().distance_to(gift._mouth()), 0.2, "the jar is between his lips")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gift._time > CedarBoss.Gift.BITES + 0.05, 2.0))
	assert_true(_cedar.look._bitten.visible and not _cedar.look._whole.visible, "its lid is bitten off")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 9.0), "then he says what he thinks of it")
	Dialogue._choose(0)
	assert_true(_cedar.is_awake())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gifts().is_empty(), 5.0), "it ends without a cutscene too")
	assert_true(_player.camera.current)
	assert_false(_player.is_talking)
	assert_eq(_cedar.state_machine.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(_player.equipment.right_hand.visible)


func test_escape_skips_the_gift_and_opens_no_menu() -> void:
	Inventory.add(&"tree_sap", 1)
	await _start(0)
	var menu := PAUSE.instantiate() as CanvasLayer
	_root.add_child(menu)
	_cedar.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 3.0))
	Dialogue._choose(0)
	await wait_process_frames(3)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	get_viewport().push_input(key)
	assert_false(menu.visible)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 1.0), "straight to his second line")
	Dialogue._choose(0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _gifts().is_empty(), 5.0))
	get_viewport().push_input(key)
	assert_true(menu.visible, "the key is free again")
	get_tree().paused = false


func test_the_camera_at_his_fist_never_comes_back_after_the_entrance() -> void:
	Inventory.add(&"tree_sap", 1)
	await _start(0)
	_cedar.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 3.0))
	Dialogue._choose(0)
	var gift := _gifts()[0] as CedarBoss.Gift
	gift.set_process(false)
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	gift._fly_to_fist(cutscene, 0.1)
	assert_true(gift._camera.current, "it flies to his fist")
	_cedar.anim_player.play(&"entrance")
	gift._fly_to_fist(cutscene, 0.1)
	assert_false(gift._camera.current, "the entrance has its own")
	_cedar.anim_player.stop()
	gift._fly_to_fist(cutscene, 0.1)
	assert_false(gift._camera.current, "also when his clip ends before the scene")
	gift.free()
	_player.exit_dialogue()


func test_he_turns_before_the_second_row() -> void:
	await _start(1)
	_cedar.state_machine.change_state(&"Chase")
	_cedar.use_attack(CedarBoss.ROOT_RUN)
	_cedar.state_machine.change_state(&"Attack")
	await wait_physics_frames(3)
	var first := _cedar._strikes[0].place.basis.z
	_player.global_position = Vector3(-4.0, 0.05, -1.0)
	assert_true(await wait_until(func() -> bool: return _cedar._strikes.size() == 2, 3.0), "second row marked")
	var second := _cedar._strikes[1].place.basis.z
	assert_gt(first.angle_to(second), deg_to_rad(40.0), "another way than the first")
	assert_lt(second.angle_to(_cedar.global_basis.z), deg_to_rad(3.0), "the way he faces")
	assert_true(_cedar._faces(_player.global_position, 8.0), "towards the player")


func test_circles_wait_where_the_player_is_going() -> void:
	await _start(1)
	_cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_cedar.state_machine.change_state(&"Attack")
	_player.global_position = Vector3(-2.0, 0.05, 3.0)
	_cedar._player_pace = Vector3(4.0, 0.0, 0.0)
	_cedar._mark_chase(CedarBoss.CHASE_WARNING, 1.0)
	assert_almost_eq(_cedar._strikes[-1].place.origin.x, -2.0 + 4.0 * CedarBoss.CHASE_WARNING, 0.3)
	_cedar.clear_strikes()


func test_roots_fill_what_they_hit_and_are_down_when_a_jumper_lands() -> void:
	await _start(1)
	var field := RootField.fill(_root, Vector3.ZERO, 1.4, 7.9)
	var many := field.get_children()
	var nearest := INF
	var count := 0
	for roots: MultiMeshInstance3D in many:
		for i in roots.multimesh.instance_count:
			var place := roots.multimesh.get_instance_transform(i)
			count += 1
			nearest = minf(nearest, Vector2(place.origin.x, place.origin.z).length())
			assert_lt(place.origin.y + place.basis.y.length() * 0.5, JUMP_TOP * 0.75, "low enough to clear")
	assert_gt(count, 120)
	assert_lt(nearest, 3.0, "not only at the edge")
	await wait_seconds(RootField.UP + RootField.STAND + RootField.DROP + 0.05)
	assert_lt(many[0].position.y, RootField.STUMP - RootField.HEIGHT + 0.05, "down again")
	var left: WeakRef = weakref(field)
	field = null
	many.clear()
	assert_true(await wait_until(func() -> bool: return left.get_ref() == null, 2.0), "and gone")


func test_sapling_is_solid_but_holds_nobody() -> void:
	await _start(0)
	var sapling := SAPLING.instantiate() as StaticBody3D
	sapling.position = Vector3(8, 0, 8)
	_root.add_child(sapling)
	var stem := sapling.get_node(^"Stem") as CollisionShape3D
	_player.global_position = Vector3(8.03, 1.2, 8.0)
	_player.velocity = Vector3.ZERO
	await wait_physics_frames(5)
	assert_true(await wait_until(_player.is_on_floor, 2.0))
	assert_lt(_player.global_position.y, 0.1, "presses it down instead of standing on it")
	assert_true(stem.disabled)
	_player.global_position = Vector3(9.0, 0.05, 8.0)
	await wait_physics_frames(3)
	assert_false(stem.disabled, "solid again")
	assert_true(_player.test_move(Transform3D(Basis(), Vector3(9.0, 0.05, 8.0)), Vector3(-1.4, 0, 0)), "you cannot walk through it")


func test_ring_thorns_fade_calmly_beside_a_shaking_camera() -> void:
	await _start(1)
	var camera := Camera3D.new()
	_root.add_child(camera)
	camera.make_current()
	var ring := ThornRing.spawn(_cedar, Vector3.ZERO, 7.6, 10.0, 8.0, 0.0)
	await wait_seconds(1.2)
	var near := ring._meshes[0]
	var turns := 0
	var last := near.transparency
	var way := 0.0
	for i in 60:
		camera.global_position = near.global_position + Vector3.UP * (ThornRing.FADES_AT + (0.3 if i % 4 < 2 else -0.3))
		await get_tree().process_frame
		var step := near.transparency - last
		last = near.transparency
		if step * way < 0.0:
			turns += 1
		if step != 0.0:
			way = step
	assert_eq(turns, 0, "never goes back and forth")
	ring.queue_free()


func _walk(way: Vector3) -> void:
	var local := way.normalized().rotated(Vector3.UP, -_player.spring_arm_pivot.global_rotation.y)
	for pair: Array in [[&"left", -local.x], [&"right", local.x], [&"forward", -local.z], [&"back", local.z]]:
		if pair[1] > 0.01:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _stop() -> void:
	for action: StringName in [&"left", &"right", &"forward", &"back"]:
		Input.action_release(action)


func test_his_roots_and_arms_stop_the_hero_and_hold_nobody() -> void:
	await _start(0)
	assert_true(await wait_until(func() -> bool: return _cedar.anim_player.current_animation == &"tend", 2.0))
	var capsules := (_cedar.rooted._arms.get_children() + _cedar.rooted._roots.get_children()).filter(func(part: CollisionShape3D) -> bool: return part.shape is CapsuleShape3D)
	for i in 12:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12)
		_player.global_position = out * 3.4 + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
		var deepest := INF
		for k in 75:
			_walk(-out)
			await get_tree().physics_frame
			for shape: CollisionShape3D in capsules:
				var capsule := shape.shape as CapsuleShape3D
				var half := shape.global_basis.y * (capsule.height * 0.5 - capsule.radius)
				var chest := _player.global_position + Vector3.UP * 0.3
				var near := Geometry3D.get_closest_points_between_segments(shape.global_position - half, shape.global_position + half, chest, chest + Vector3.UP * 0.4)
				deepest = minf(deepest, near[0].distance_to(near[1]) - capsule.radius - 0.3)
		assert_gt(deepest, -0.08, "not inside them, from side %d" % i)
		var from := _player.global_position
		for k in 180:
			if (_player.global_position - from).dot(out) > 0.75:
				break
			_walk(out)
			await get_tree().physics_frame
		_stop()
		assert_gt((_player.global_position - from).dot(out), 0.7, "and away again, from side %d" % i)


func test_his_hands_never_hold_the_hero_between_them() -> void:
	await _start(0)
	assert_true(await wait_until(func() -> bool: return _cedar.anim_player.current_animation == &"tend", 2.0))
	var out := -_cedar.global_basis.z
	for i in 10:
		_player.global_position = _cedar.global_position + out * 2.9 + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
		_cedar.anim_player.seek(2.0 * i, true)
		for k in 80:
			_walk(-out)
			await get_tree().physics_frame
		var frames := 0
		while (_player.global_position - _cedar.global_position).dot(out) < 2.3 and frames < 200:
			_walk(out)
			await get_tree().physics_frame
			frames += 1
		_stop()
		assert_lt(frames, 75, "walks straight away again at %d s" % (2 * i))


func test_he_sits_still_with_both_hands_round_his_sapling() -> void:
	await _start(0)
	assert_true(await wait_until(func() -> bool: return _cedar.anim_player.current_animation == &"tend", 2.0))
	await wait_seconds(0.4)
	var middle := _cedar.to_global(Vector3(0.0, 0.0, -1.486))
	var chest := _cedar.look.bone_place(&"mixamorig_Spine2")
	var breath := 0.0
	var first: Array[Vector3] = []
	for i in 12:
		_cedar.anim_player.seek(i + 0.5, true)
		await wait_physics_frames(2)
		breath = maxf(breath, _cedar.look.bone_place(&"mixamorig_Spine2").distance_to(chest))
		for side in 2:
			var bone: StringName = [&"mixamorig_LeftHandMiddle1", &"mixamorig_RightHandMiddle1"][side]
			var at := _cedar.look.bone_place(bone)
			if first.size() < 2:
				first.append(at)
				assert_lt(Vector2(at.x - middle.x, at.z - middle.z).length(), 0.75, "beside the sapling")
			assert_lt(at.distance_to(first[side]), 0.03, "the hand stays where it lies")
	assert_gt(breath, 0.01, "he breathes")
	assert_gt(first[0].distance_to(first[1]), 0.6, "one on each side")
	assert_eq(_root.find_children("*", "GPUParticles3D", false, false).size(), 0, "no loose bits round him")


func test_nothing_of_it_is_solid_in_the_fight() -> void:
	await _start(1)
	await wait_physics_frames(3)
	assert_eq(_cedar.rooted._arms.collision_layer, 0)
	assert_eq(_cedar.rooted._roots.collision_layer, 0)


func test_torn_earth_stays_through_the_fight_and_heals_after_a_reset() -> void:
	await _start(1)
	await wait_seconds(0.8)
	var heaps: Array = _cedar.rooted._heaps[0]
	var high: float = heaps[0].scale.y
	_cedar.rooted.heave(0, 0.2)
	await wait_seconds(0.3)
	_cedar.rooted.break_up(0)
	await wait_seconds(0.3)
	assert_gt(heaps[0].scale.y, CedarBoss.Rooted.BROKEN.y, "slumps, does not vanish")
	await wait_seconds(6.0)
	assert_true(heaps[0].visible)
	assert_gt(heaps[0].scale.y, 0.5, "still lies there")
	_cedar.reset_fight()
	await wait_seconds(0.8)
	assert_almost_eq(heaps[0].scale.y, high, 0.8, "heaped up again")
