extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const RICE := &"rice_ball"

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")
	_player.stats.stamina_regen_enabled = false


func after_each() -> void:
	get_tree().paused = false
	for action: StringName in [&"attack", &"block", &"dodge", &"forward", &"back", &"left", &"right", &"jump"]:
		Input.action_release(action)


func after_all() -> void:
	Inventory.load_state({})


func _add_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)
	return body


func _send(action: StringName, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(action: StringName) -> void:
	_send(action, true)
	_send(action, false)


func _state() -> StringName:
	return _player.state_machine.current_state.name


func _reach(state: StringName, seconds: float = 1.0) -> bool:
	return await wait_until(func() -> bool: return _state() == state, seconds)


func _hold(id: StringName) -> void:
	Inventory.add(id, 1)
	_player.equip(id)
	await wait_physics_frames(1)


func _hurt() -> void:
	_player.hurtbox.take_hit(1.0, _player.global_position + Vector3.FORWARD)
	assert_eq(_state(), &"Hurt")


func _wait_until_left(state: StringName) -> int:
	var from := Engine.get_physics_frames()
	while _state() == state and Engine.get_physics_frames() - from < 120:
		await get_tree().physics_frame
	return Engine.get_physics_frames() - from


func _yaw_error(direction: Vector3) -> float:
	return rad_to_deg((-_player.armature.global_basis.z).angle_to(direction))


func test_a_press_late_in_a_hurt_happens_right_after(action: StringName = use_parameters([&"attack", &"dodge", &"block"])) -> void:
	_hurt()
	await wait_seconds(_player.hurt_duration - 0.12)
	assert_eq(_state(), &"Hurt")
	_tap(action)
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(3)
	assert_eq(_state(), StringName(String(action).capitalize()))


func test_a_press_too_early_is_forgotten() -> void:
	_player.hurt_duration = 0.6
	_hurt()
	_tap(&"attack")
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(5)
	assert_eq(_state(), &"Idle")


func test_an_attack_pressed_just_before_landing_swings_on_the_ground() -> void:
	_tap(&"jump")
	assert_true(await _reach(&"Fall"))
	assert_true(await wait_until(func() -> bool: return _player.global_position.y < 0.45, 2.0))
	assert_eq(_state(), &"Fall")
	_tap(&"attack")
	assert_true(await _reach(&"Attack", 0.4))


func test_the_last_press_wins() -> void:
	_hurt()
	await wait_seconds(_player.hurt_duration - 0.12)
	_tap(&"attack")
	_tap(&"dodge")
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(3)
	assert_eq(_state(), &"Dodge")
	await _wait_until_left(&"Dodge")
	await wait_physics_frames(5)
	assert_eq(_state(), &"Idle", "the attack is not kept")


func test_a_remembered_attack_never_swings_food() -> void:
	Inventory.add(RICE, 1)
	_hurt()
	await wait_seconds(_player.hurt_duration - 0.12)
	_tap(&"attack")
	_player.equip(RICE)
	assert_true(_player.holds_food())
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(5)
	assert_eq(_state(), &"Idle")
	assert_eq(Inventory.count(RICE), 1, "not eaten either")


func test_a_press_does_not_outlive_a_pause() -> void:
	_hurt()
	_tap(&"attack")
	get_tree().paused = true
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.5)
	get_tree().paused = false
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(5)
	assert_eq(_state(), &"Idle")


func test_the_end_of_a_swing_cancels_only_after_its_hit(action: StringName = use_parameters([&"dodge", &"block"])) -> void:
	for id: StringName in [&"sword", &"wooden_mallet", &"twin_sickles", &"katana"]:
		await _hold(id)
		_player.stats.set_current(100.0, 100.0)
		_tap(&"attack")
		assert_eq(_state(), &"Attack")
		var step := _player.attack_step
		var opened := false
		var from := Engine.get_physics_frames()
		var frames := 0
		var pressed := false
		while _state() == &"Attack" and frames < 120:
			if not pressed and frames / 60.0 >= step.hit_start:
				pressed = true
				_send(action, true)
			await get_tree().physics_frame
			frames = Engine.get_physics_frames() - from
			opened = opened or _player.hitbox.monitoring
		assert_true(opened, "%s could still hit" % id)
		assert_eq(_state(), StringName(String(action).capitalize()), String(id))
		assert_between(frames / 60.0, step.hit_end, step.duration - 0.08, "%s left early" % id)
		_send(action, false)
		assert_true(await _reach(&"Idle"))
		await wait_physics_frames(2)
		assert_false(_player.hitbox.monitoring)
		await wait_seconds(0.2)
		assert_eq(_player.anim_tree.get("parameters/Attack/blend_amount"), 0.0)
		_player.free_hands()


func test_a_dodge_step_is_short_and_costs_stamina() -> void:
	var from := _player.global_position
	_send(&"right", true)
	_tap(&"dodge")
	assert_eq(_state(), &"Dodge")
	assert_eq(_player.stats.current_stamina, 100.0 - _player.dodge_stamina_cost)
	_send(&"right", false)
	var frames := await _wait_until_left(&"Dodge")
	var moved := _player.global_position - from
	assert_almost_eq(moved.x, _player.dodge_distance, 0.15)
	assert_almost_eq(moved.z, 0.0, 0.05)
	assert_almost_eq(frames / 60.0, _player.dodge_time, 0.04)
	assert_eq(_player.armature.rotation.x, 0.0)
	assert_eq(_player.armature.rotation.z, 0.0)
	assert_eq(_player.armature.position.y, 0.0)


func test_a_dodge_without_a_direction_goes_back_and_keeps_facing() -> void:
	var from := _player.global_position
	_tap(&"dodge")
	await _wait_until_left(&"Dodge")
	assert_gt(_player.global_position.z - from.z, 1.7)
	assert_almost_eq(_yaw_error(Vector3.FORWARD), 0.0, 1.0)


func test_no_dodge_without_stamina() -> void:
	_player.stats.set_current(100.0, _player.dodge_stamina_cost - 1.0)
	_tap(&"dodge")
	await wait_physics_frames(2)
	assert_eq(_state(), &"Idle")
	assert_eq(_player.stats.current_stamina, _player.dodge_stamina_cost - 1.0)


func test_a_dodge_does_not_stop_a_hit() -> void:
	_tap(&"dodge")
	await wait_physics_frames(3)
	var before := _player.stats.current_health
	_player.hurtbox.take_hit(10.0, _player.global_position + Vector3.FORWARD)
	assert_eq(_player.stats.current_health, before - 10.0)
	assert_eq(_state(), &"Hurt")
	assert_eq(_player.armature.rotation.x, 0.0, "stands straight again")


func test_a_second_dodge_pressed_in_the_first_follows_it() -> void:
	var from := _player.global_position
	_tap(&"dodge")
	await wait_physics_frames(8)
	_tap(&"dodge")
	await wait_seconds(0.6)
	assert_eq(_player.stats.current_stamina, 100.0 - 2.0 * _player.dodge_stamina_cost)
	assert_gt(_player.global_position.z - from.z, 3.4)


func test_a_dodge_out_of_a_guard_goes_back_into_it() -> void:
	_send(&"block", true)
	assert_true(await _reach(&"Block"))
	_tap(&"dodge")
	assert_eq(_state(), &"Dodge")
	assert_true(await _reach(&"Block", 0.5))
	assert_true(_player.is_blocking)


func test_a_swing_goes_where_the_player_moves() -> void:
	_player.spring_arm_pivot.rotation.y = 0.5
	var ways := {&"right": Vector3.RIGHT, &"back": Vector3.BACK, &"left": Vector3.LEFT, &"forward": Vector3.FORWARD}
	for way: StringName in ways:
		_send(way, true)
		await wait_physics_frames(1)
		_tap(&"attack")
		assert_eq(_state(), &"Attack")
		assert_almost_eq(_yaw_error((ways[way] as Vector3).rotated(Vector3.UP, 0.5)), 0.0, 1.0, String(way))
		_send(way, false)
		assert_true(await _reach(&"Idle"))
		_player.stats.set_current(100.0, 100.0)


func test_a_swing_from_a_stand_goes_where_the_camera_looks() -> void:
	_player.spring_arm_pivot.rotation.y = 2.0
	_tap(&"attack")
	assert_almost_eq(_yaw_error(Vector3.FORWARD.rotated(Vector3.UP, 2.0)), 0.0, 1.0)


func test_a_locked_swing_goes_at_the_target_whatever_the_keys_say() -> void:
	var target := _add_box(Vector3(-4, 0.5, -4), Vector3(0.6, 1, 0.6))
	target.add_to_group(LockOnComponent.GROUP)
	_player.lock_on._set_target(target)
	_send(&"back", true)
	await wait_physics_frames(1)
	_tap(&"attack")
	var to := target.global_position - _player.global_position
	assert_almost_eq(_yaw_error(to * Vector3(1, 0, 1)), 0.0, 2.0)


func _pull(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_one_trigger_pull_is_one_swing() -> void:
	for quick: bool in [false, true]:
		_player.quick_combat = quick
		_player.stats.set_current(100.0, 100.0)
		for value: float in [0.3, 0.6, 0.9, 1.0]:
			_pull(JOY_AXIS_TRIGGER_RIGHT, value)
			await wait_physics_frames(1)
		assert_eq(_state(), &"Attack")
		await wait_seconds(0.9)
		_pull(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		assert_eq(_player.stats.current_stamina, 90.0 if quick else 80.0, "quick %s" % quick)
		assert_true(await _reach(&"Idle"))
	_pull(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	assert_eq(_state(), &"Attack", "the next pull swings again")
	_pull(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func test_old_combat_has_none_of_it() -> void:
	_player.quick_combat = false
	_tap(&"dodge")
	await wait_physics_frames(2)
	assert_eq(_state(), &"Idle", "no dodge")
	_hurt()
	await wait_seconds(_player.hurt_duration - 0.12)
	_tap(&"attack")
	await _wait_until_left(&"Hurt")
	await wait_physics_frames(3)
	assert_eq(_state(), &"Idle", "nothing remembered")
	_send(&"right", true)
	await wait_physics_frames(1)
	_tap(&"attack")
	assert_almost_eq(_yaw_error(Vector3.FORWARD), 0.0, 1.0, "swings where the camera looks")
	_send(&"block", true)
	assert_true(await wait_until(func() -> bool: return _player.state_machine.current_state._hit_ended, 1.0))
	await wait_physics_frames(2)
	assert_eq(_state(), &"Attack", "the end is not cut")


func test_dodge_keys_belong_to_nothing_else_in_play() -> void:
	for event in InputMap.action_get_events(&"dodge"):
		for action in InputMap.get_actions():
			if action != &"dodge" and action != &"take_half" and not String(action).begins_with("ui_"):
				assert_false(InputMap.event_is_action(event, action), "%s and %s" % [event.as_text(), action])
