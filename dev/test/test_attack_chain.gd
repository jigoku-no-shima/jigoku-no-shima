extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const WEAPONS: Array[StringName] = [&"sword", &"destiny_sword", &"katana", &"axe", &"oni_club", &"tanto", &"naginata", &"wooden_mallet", &"twin_sickles"]

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	_root.add_child(ground)
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")


func after_each() -> void:
	get_tree().paused = false


func after_all() -> void:
	Inventory.load_state({})


func _press() -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = &"attack"
		event.pressed = down
		Input.parse_input_event(event)
	await wait_physics_frames(2)


func _state() -> StringName:
	return _player.state_machine.current_state.name


func _attacking() -> bool:
	return _state() == &"Attack"


func _weapon(id: StringName) -> EquipmentData:
	return Player.FISTS if id == &"" else Items.get_item(id) as EquipmentData


func _hold(id: StringName) -> void:
	if id != &"":
		Inventory.add(id, 1)
		_player.equip(id)
	await wait_physics_frames(1)


func _enemy(scene: PackedScene) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = Vector3(0, 0.05, -1.1)
	_root.add_child(enemy)
	await wait_physics_frames(3)
	_player.spring_arm_pivot.rotation.y = _player.yaw_toward(enemy.global_position)
	return enemy


func _wait_for_hit() -> void:
	var before: int = get_signal_emit_count(_player.hitbox, "hit_landed")
	assert_true(await wait_until(func() -> bool: return get_signal_emit_count(_player.hitbox, "hit_landed") > before, 1.0), "hit")


func test_every_step_has_its_clip_and_a_hit_window_the_next_swing_cannot_cut(id: StringName = use_parameters([&""] + WEAPONS)) -> void:
	var weapon := _weapon(id)
	assert_gt(weapon.combo.size(), 1, "a chain")
	assert_not_null(weapon.slash)
	assert_not_null(weapon.swing_sound)
	assert_not_null(weapon.hit_sound)
	var clips := _player.get_node(^"AnimationPlayer") as AnimationPlayer
	for step in weapon.combo:
		assert_true(clips.has_animation(step.anim), String(step.anim))
		assert_lt(step.hit_start, step.hit_end)
		assert_lte(step.hit_end + 0.034, step.chain_at, "%s hits before the next can start" % step.anim)
		assert_gt(step.hit_start, Player.ATTACK_BLEND_IN, String(step.anim))


func test_the_heavier_clip_is_as_long_as_the_plain_one(id: StringName = use_parameters([&""] + WEAPONS)) -> void:
	var clips := _player.get_node(^"AnimationPlayer") as AnimationPlayer
	for step in _weapon(id).combo:
		var heavier := StringName("attacks/%s" % step.anim)
		if clips.has_animation(heavier):
			assert_almost_eq(clips.get_animation(heavier).length, clips.get_animation(step.anim).length, 0.01, String(step.anim))
			assert_eq(_player._strike_clip(step.anim), heavier)


func test_a_hit_shows_where_it_came_from() -> void:
	var clip := (_player.anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"HurtClip") as AnimationNodeAnimation
	var ahead := -_player.armature.global_basis.z
	_player.hurtbox.take_hit(1.0, _player.global_position + ahead)
	assert_eq(clip.animation, &"attacks/hurt_front")
	_player.hurtbox.take_hit(1.0, _player.global_position - ahead)
	assert_eq(clip.animation, &"attacks/hurt_back")


func test_a_hit_leaves_both_hands_on_a_big_weapon() -> void:
	var hurt := (_player.anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Hurt") as AnimationNodeOneShot
	await _hold(&"oni_club")
	await wait_seconds(0.3)
	_player.play_hurt()
	assert_false(hurt.is_path_filtered(Player.ARM_TRACKS[0]))
	_player.equipment.unequip_all()
	await wait_seconds(0.3)
	_player.play_hurt()
	assert_true(hurt.is_path_filtered(Player.ARM_TRACKS[0]))


func test_every_weapon_has_a_blade_for_its_trail(id: StringName = use_parameters(WEAPONS)) -> void:
	await _hold(id)
	var model := _player.equipment.weapon_model()
	var base := model.get_node(^"Base") as Node3D
	var tip := model.get_node(^"Tip") as Node3D
	assert_gt(tip.position.distance_to(base.position), 0.2)
	var size := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		size = size.merge(model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb())
	var short := size.end - tip.position
	assert_lt(minf(absf(short.x), absf(short.y)), 0.03, "ends at the tip")


func test_presses_walk_through_the_chain_and_start_over() -> void:
	await _hold(&"sword")
	var combo := _weapon(&"sword").combo
	await _press()
	for i in combo.size() + 1:
		assert_eq(_player.attack_step, combo[i % combo.size()])
		var now := _player.attack_step
		await _press()
		assert_true(await wait_until(func() -> bool: return _player.attack_step != now, 1.0), "next one came")


func test_a_press_soon_after_goes_on_and_a_late_one_starts_over() -> void:
	await _hold(&"sword")
	var combo := _weapon(&"sword").combo
	await _press()
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	await _press()
	assert_eq(_player.attack_step, combo[1], "soon")
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	await wait_seconds(_player.chain_grace + 0.1)
	await _press()
	assert_eq(_player.attack_step, combo[0], "late")


func test_another_weapon_starts_its_own_chain() -> void:
	await _hold(&"sword")
	await _press()
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	await _hold(&"axe")
	await _press()
	assert_eq(_player.attack_step, _weapon(&"axe").combo[0])


func test_an_item_without_a_chain_still_swings_its_one_attack() -> void:
	var item := EquipmentData.new()
	item.id = &"test_chainless"
	item.category = ItemData.Category.WEAPON
	item.slot = &"both_hands"
	item.attack_anim = &"attack_dual_hand_chop"
	item.attack_duration = 0.4
	item.attack_hit_start = 0.1
	item.attack_hit_end = 0.2
	_player.equipment.equip(item)
	assert_eq(_player.attack_step.anim, &"attack_dual_hand_chop")
	assert_eq([_player.attack_duration, _player.attack_hit_start, _player.attack_hit_end], [0.4, 0.1, 0.2])
	await _press()
	assert_true(_attacking())
	await _press()
	await wait_seconds(0.4)
	assert_true(_attacking(), "swings again")


func test_the_hit_window_stays_whole_while_mashing() -> void:
	await _hold(&"axe")
	var step := _weapon(&"axe").combo[0]
	await _press()
	var open := 0
	while _player.attack_step == step and _attacking():
		await _press()
		if _player.hitbox.monitoring:
			open += 2
	assert_almost_eq(open / 60.0, (step.hit_end - step.hit_start) * (1.0 - step.contact) + 0.034, 0.035)
	assert_gt(open, 1)


func test_one_swing_hits_an_enemy_once() -> void:
	await _hold(&"destiny_sword")
	var enemy := await _enemy(GAKI)
	enemy.stats._base[StatNames.MAX_HEALTH] = 1000.0
	enemy.stats.set_current(1000.0, 100.0)
	watch_signals(enemy.hurtbox)
	await _press()
	await wait_seconds(_player.attack_duration + 0.2)
	assert_signal_emit_count(enemy.hurtbox, "hit_received", 1)


func test_a_hit_freezes_both_for_a_moment_and_keeps_the_press() -> void:
	await _hold(&"oni_club")
	var enemy := await _enemy(GAKI)
	enemy.stats._base[StatNames.MAX_HEALTH] = 1000.0
	enemy.stats.set_current(1000.0, 100.0)
	watch_signals(_player.hitbox)
	await _press()
	await _wait_for_hit()
	assert_true(_player.is_hit_stopped())
	assert_false(_player.anim_tree.can_process())
	assert_false(enemy.state_machine.can_process())
	assert_eq(Engine.time_scale, 1.0, "the world goes on")
	await _press()
	assert_true(await wait_until(func() -> bool: return not _player.is_hit_stopped(), 0.5), "ends")
	await wait_physics_frames(1)
	assert_true(_player.anim_tree.can_process())
	assert_true(enemy.state_machine.can_process())
	assert_true(enemy.anim_player.can_process())
	assert_true(await wait_until(func() -> bool: return _player.attack_step == _weapon(&"oni_club").combo[1], 1.0), "the press counted")


func test_a_boss_never_freezes() -> void:
	await _hold(&"wooden_mallet")
	var boss := await _enemy(MEZU)
	watch_signals(_player.hitbox)
	await _press()
	await _wait_for_hit()
	assert_true(_player.is_hit_stopped())
	assert_true(boss.state_machine.can_process())
	assert_true(boss.anim_player.can_process())


func test_pausing_inside_a_hit_stop_is_safe() -> void:
	await _hold(&"wooden_mallet")
	await _enemy(MEZU)
	watch_signals(_player.hitbox)
	await _press()
	await _wait_for_hit()
	get_tree().paused = true
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.4)
	assert_true(_player.is_hit_stopped(), "waits for the menu")
	get_tree().paused = false
	assert_true(await wait_until(func() -> bool: return not _player.is_hit_stopped(), 0.5))
	await wait_physics_frames(1)
	assert_true(_player.anim_tree.can_process())


func test_an_enemy_gone_inside_a_hit_stop_is_safe() -> void:
	await _hold(&"wooden_mallet")
	var enemy := await _enemy(GAKI)
	watch_signals(_player.hitbox)
	await _press()
	await _wait_for_hit()
	enemy.free()
	assert_true(await wait_until(func() -> bool: return not _player.is_hit_stopped(), 0.5))
	await wait_physics_frames(1)
	assert_true(_player.anim_tree.can_process())


func test_the_camera_comes_back_after_a_kick() -> void:
	var rest := _player.camera.basis
	_player._kick_camera(Vector3.RIGHT, 2.0)
	await wait_seconds(0.04)
	assert_false(_player.camera.basis.is_equal_approx(rest), "pushed")
	await wait_seconds(0.4)
	assert_true(_player.camera.basis.is_equal_approx(rest))


func test_a_swing_leaves_a_trail_that_fades() -> void:
	await _hold(&"sword")
	var trail := _player.slash_effect.trail
	await _press()
	assert_true(await wait_until(func() -> bool: return (trail.mesh as ImmediateMesh).get_surface_count() > 0, 1.0), "painted")
	assert_true(await wait_until(func() -> bool: return not trail.visible, 1.5), "gone")


func test_a_hit_mid_swing_flashes_the_player_and_not_the_trail() -> void:
	await _hold(&"sword")
	var trail := _player.slash_effect.trail
	await _press()
	assert_true(await wait_until(func() -> bool: return trail.visible, 1.0), "swinging")
	_player.hurtbox.take_hit(1.0, _player.global_position + Vector3.FORWARD)
	assert_not_null((_player.equipment.weapon_model().find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_overlay, "weapon")
	assert_null(trail.material_overlay, "trail")
	assert_null(_player.slash_effect.left_trail.material_overlay, "left trail")


func test_a_slam_bursts_from_the_ground_and_cleans_up() -> void:
	await _hold(&"wooden_mallet")
	await _press()
	var marks := func() -> int: return _root.get_children().filter(func(node: Node) -> bool: return node is Decal).size()
	assert_true(await wait_until(func() -> bool: return marks.call() == 1, 1.0), "slammed")
	assert_true(await wait_until(func() -> bool: return marks.call() == 0, 5.0), "freed")


func test_the_katana_is_drawn_again_after_it_went_back_to_the_hip() -> void:
	await _hold(&"katana")
	await _press()
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.waist_left)
	await _press()
	assert_eq(_player.attack_step, _weapon(&"katana").combo[0])


func test_the_katana_stays_in_hand_inside_the_chain() -> void:
	await _hold(&"katana")
	var combo := _weapon(&"katana").combo
	await _press()
	for i in combo.size() + 1:
		_player.stats.set_current(100.0, 100.0)
		var now := _player.attack_step
		assert_true(await wait_until(func() -> bool: return _player.hitbox.monitoring, 1.0))
		assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.weapon_grip)
		await _press()
		assert_true(await wait_until(func() -> bool: return _player.attack_step != now, 1.0), "next one came")
		if i < combo.size() - 1:
			assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.weapon_grip, "no sheath between swings")


func test_the_katana_guards_in_hand_and_goes_back() -> void:
	await _hold(&"katana")
	_player.state_machine.change_state(&"Block")
	Input.action_press(&"block")
	await wait_seconds(0.2)
	assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.weapon_grip)
	Input.action_release(&"block")
	await wait_seconds(0.3)
	assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.waist_left)


func test_a_two_handed_guard_moves_both_arms_and_a_one_handed_one_leaves_the_sword_arm() -> void:
	var guard := (_player.anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Block") as AnimationNodeBlend2
	for id: StringName in [&"axe", &"sword", &"oni_club", &"katana", &"naginata", &"wooden_mallet", &"twin_sickles", &"tanto"]:
		await _hold(id)
		var two: bool = _weapon(id).slot == &"both_hands"
		assert_eq(_weapon(id).block_anim != &"", two, String(id))
		for track in Player.GUARD_ARMS:
			assert_eq(guard.is_path_filtered(track), two, "%s %s" % [id, track])
	var clips := _player.get_node(^"AnimationPlayer") as AnimationPlayer
	for id in WEAPONS:
		for clip: StringName in [_weapon(id).hold_anim, _weapon(id).block_anim]:
			assert_true(clip == &"" or clips.has_animation(clip), "%s %s" % [id, clip])


func test_a_two_handed_guard_stays_weak() -> void:
	await _hold(&"oni_club")
	assert_eq(_player.guard_damage_share(), 0.75)
	assert_eq(_player.parry_window(), 0.0)


func test_a_shield_keeps_its_arm_and_skips_the_left_jab() -> void:
	await _hold(&"iron_shield")
	await wait_seconds(0.2)
	assert_eq(_player.anim_tree.get("parameters/HoldShield/blend_amount"), 1.0)
	await _press()
	assert_eq(_player.attack_step, Player.FISTS.combo[1])
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	_player.unequip_item(&"iron_shield")
	await wait_seconds(0.4)
	assert_eq(_player.anim_tree.get("parameters/HoldShield/blend_amount"), 0.0)
	await _press()
	assert_eq(_player.attack_step, Player.FISTS.combo[0])


func test_nothing_sticks_when_a_swing_is_cut_short(id: StringName = use_parameters([&""] + WEAPONS)) -> void:
	await _hold(id)
	for wait: float in [0.05, 0.12, 0.2, 0.3]:
		await _press()
		await wait_seconds(wait)
		_player.hurtbox.take_hit(1.0, _player.global_position + Vector3.FORWARD)
		await wait_seconds(0.6)
		assert_eq(_state(), &"Idle")
		assert_eq(_player.anim_tree.get("parameters/Attack/blend_amount"), 0.0)
		assert_false(_player.hitbox.monitoring)
		assert_true(_player.anim_tree.can_process())
		if id == &"katana":
			assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.waist_left)


func test_changing_weapons_inside_a_swing_is_safe() -> void:
	var from := &"wooden_mallet"
	for id: StringName in [&"sword", &"katana", &"tanto", &"oni_club", &"axe", &"katana", &"naginata"]:
		await _hold(from)
		await _press()
		await wait_seconds(0.15)
		await _hold(id)
		await _press()
		assert_true(await wait_until(func() -> bool: return not _attacking(), 3.0), "ends")
		await wait_seconds(0.3)
		var model := _player.equipment.weapon_model()
		assert_eq(model.scene_file_path, _weapon(id).model.resource_path)
		assert_eq(model.get_parent(), _player.equipment.waist_left if id == &"katana" else _player.equipment.weapon_grip)
		assert_eq(_player.anim_tree.get("parameters/Attack/blend_amount"), 0.0)
		from = id
		_player.free_hands()


func test_a_weapon_swap_waits_for_the_running_swing_to_end() -> void:
	await _hold(&"tanto")
	await _press()
	var step := _weapon(&"tanto").combo[0]
	await _hold(&"wooden_mallet")
	assert_true(_attacking())
	assert_eq(_player.attack_step, step)
	assert_eq(_player.attack_duration, step.duration)
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.0))
	assert_eq(_player.attack_step, _weapon(&"wooden_mallet").combo[0])
	await _hold(&"katana")
	await _press()
	await _hold(&"tanto")
	await _hold(&"katana")
	assert_eq(_player.equipment.weapon_model().get_parent(), _player.equipment.weapon_grip, "in hand while it strikes")


func test_a_slam_with_the_mallet_put_away_or_changed_to_food_is_safe() -> void:
	Inventory.add(&"stew", 1)
	for id: StringName in [&"wooden_mallet", &"stew"]:
		await _hold(&"wooden_mallet")
		await _press()
		assert_true(_attacking())
		_player.equip(id)
		assert_true(await wait_until(func() -> bool: return not _attacking(), 1.5))
	assert_eq(_state(), &"Idle")


func test_one_pull_of_the_trigger_eats_once() -> void:
	Inventory.add(&"stew", 3)
	_player.equip(&"stew")
	_player.stats.set_current(10.0, 100.0)
	watch_signals(_player)
	for pull: float in [0.4, 0.6, 0.8, 1.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_TRIGGER_RIGHT
		event.axis_value = pull
		Input.parse_input_event(event)
		await wait_physics_frames(2)
		_player._next_eat_msec = 0
	assert_eq(Inventory.count(&"stew"), 2)
	assert_eq(_state(), &"Idle")
	var let_go := InputEventJoypadMotion.new()
	let_go.axis = JOY_AXIS_TRIGGER_RIGHT
	Input.parse_input_event(let_go)
	await wait_physics_frames(2)


func test_a_stab_leaves_a_ring() -> void:
	await _hold(&"tanto")
	await _press()
	var rings := func() -> int: return _root.get_children().filter(func(node: Node) -> bool: return node is ImpactEffect).size()
	assert_true(await wait_until(func() -> bool: return rings.call() == 1, 1.0), "ring")
	assert_true(await wait_until(func() -> bool: return rings.call() == 0, 1.0), "freed")


func test_the_loudest_moment_of_a_swing_lands_in_its_hit_window(id: StringName = use_parameters([&""] + WEAPONS)) -> void:
	await _hold(id)
	var weapon := _weapon(id)
	for step in weapon.combo:
		_player._load_step(weapon.combo.find(step))
		var loudest := maxf(_player.swing_sound_start(), 0.0) + weapon.swing_sound_peak
		assert_between(loudest, step.hit_start, step.hit_end, String(step.anim))


func test_a_pair_has_one_copy_and_one_trail_in_each_hand() -> void:
	await _hold(&"iron_shield")
	await _hold(&"twin_sickles")
	var worn := _player.equipment
	assert_null(worn.get_equipped(&"left_hand"), "no shield beside a pair")
	assert_eq(_player.guard_damage_share(), 0.75)
	assert_eq(_player.parry_window(), 0.0)
	var right := worn.weapon_model()
	var left := worn.weapon_model(true)
	assert_eq(right.get_parent(), worn.weapon_grip)
	assert_eq(left.get_parent(), worn.left_weapon_grip)
	var effect := _player.slash_effect
	await _press()
	for step in _weapon(&"twin_sickles").combo:
		assert_eq(_player.attack_step, step)
		assert_true(await wait_until(func() -> bool: return _player.hitbox.monitoring, 1.0))
		assert_eq(effect.trail._recording, step.hand != "left", step.hand)
		assert_eq(effect.left_trail._recording, step.hand != "right", step.hand)
		await _press()
		await wait_until(func() -> bool: return _player.attack_step != step, 1.0)
	_player.free_hands()
	await wait_physics_frames(2)
	assert_false(is_instance_valid(left), "both copies go away")
	assert_false(is_instance_valid(right))


func test_food_in_hand_mid_swing_then_eating_leaves_no_swing_behind() -> void:
	await _hold(&"katana")
	await _press()
	await wait_seconds(0.12)
	Inventory.add(&"stew", 2)
	_player.equip(&"stew")
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.5))
	_player.stats.set_current(20.0, 100.0)
	await _press()
	assert_eq(_state(), &"Idle", "eats instead of swinging")
	assert_gt(_player.stats.current_health, 20.0)
	await wait_seconds(0.4)
	assert_eq(_player.anim_tree.get("parameters/Attack/blend_amount"), 0.0)
	assert_eq(_player.anim_tree.get("parameters/Hold/blend_amount"), 0.0)


func test_a_jump_right_after_a_swing_drops_the_swing_pose() -> void:
	await _hold(&"oni_club")
	await _press()
	assert_true(await wait_until(func() -> bool: return not _attacking(), 1.5))
	var jump := InputEventAction.new()
	jump.action = &"jump"
	jump.pressed = true
	Input.parse_input_event(jump)
	await wait_seconds(0.2)
	Input.action_release(&"jump")
	assert_false(_player.is_on_floor(), "in the air")
	assert_eq(_player.anim_tree.get("parameters/Attack/blend_amount"), 0.0)
	assert_true(await wait_until(_player.is_on_floor, 2.0))


func test_every_locked_on_swing_reaches_an_enemy_it_pushed_away(id: StringName = use_parameters([&"sword", &"oni_club", &"wooden_mallet"])) -> void:
	await _hold(id)
	var enemy := await _enemy(GAKI)
	enemy.aggro_range = 0.0
	enemy.stats._base[StatNames.MAX_HEALTH] = 1000.0
	enemy.stats.set_current(1000.0, 100.0)
	_player.lock_on.toggle()
	assert_true(_player.lock_on.is_locked())
	watch_signals(_player.hitbox)
	for i in 4:
		_player.stats.set_current(100.0, 100.0)
		var step := _player.attack_step
		await _press()
		await wait_until(func() -> bool: return get_signal_emit_count(_player.hitbox, "hit_landed") > i, 1.5)
		assert_signal_emit_count(_player.hitbox, "hit_landed", i + 1, String(step.anim))
