extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SafeZone := preload("res://characters/enemies/safe_zone.gd")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const BOSS := preload("res://characters/enemies/mezu/mezu.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const RICE := &"rice_ball"


class Swallow:
	extends Node

	var action: StringName = &"jump"

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()


var _root: Node3D
var _block_entries: int = 0


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))


func after_each() -> void:
	Input.action_release(&"block")
	get_tree().paused = false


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


func _stub_player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 0.976
	shape.shape = capsule
	shape.position = Vector3.UP * 0.488
	player.add_child(shape)
	player.add_to_group("player")
	player.position = at
	_root.add_child(player)
	return player


func _real_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	_root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	assert_true(await wait_until(player.is_on_floor, 2.0), "player landed")
	return player


func _spawn(scene: PackedScene, at: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	_root.add_child(enemy)
	await wait_physics_frames(5)
	return enemy


func _state(machine: StateMachine) -> StringName:
	return machine.current_state.name if machine.current_state != null else &""


func _press(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	await wait_physics_frames(2)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_enemy_slides_off_player_head() -> void:
	var player := _stub_player(Vector3.ZERO)
	var enemy := await _spawn(GAKI, Vector3(0.05, 1.1, 0))
	enemy.state_machine.change_state(&"Chase")
	await wait_seconds(3.0)
	assert_lt(enemy.global_position.y, 0.3, "back on the ground")
	assert_gt(_flat_distance(enemy.global_position, player.global_position), 0.5)


func test_falling_enemy_does_not_steer_onto_player() -> void:
	var player := _stub_player(Vector3.ZERO)
	var enemy := await _spawn(GAKI, Vector3(1.5, 4.0, 0))
	enemy.global_position = Vector3(1.5, 4.0, 0)
	enemy.velocity = Vector3.ZERO
	enemy.state_machine.change_state(&"Chase")
	var landed: bool = await Fixtures.wait_for(get_tree(), enemy.is_on_floor, 3.0)
	assert_true(landed)
	assert_lt(enemy.global_position.y, 0.3, "landed on the ground, not the player")
	assert_gt(_flat_distance(enemy.global_position, player.global_position), 0.5)


func test_hit_does_not_end_stun() -> void:
	var player := _stub_player(Vector3(3, 0, 0))
	var enemy := await _spawn(GAKI, Vector3.ZERO)
	enemy.state_machine.change_state(&"Stunned")
	enemy.hurtbox.take_hit(1.0, player.global_position)
	await wait_physics_frames(2)
	assert_eq(_state(enemy.state_machine), &"Stunned")


func test_knockback_stops_at_safe_zone() -> void:
	var zone := Area3D.new()
	zone.set_script(SafeZone)
	zone.collision_layer = 0
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 6, 6)
	shape.shape = box
	shape.position = Vector3(3, 2, 0)
	zone.add_child(shape)
	_root.add_child(zone)
	var player := _stub_player(Vector3.ZERO)
	var enemy := await _spawn(GAKI, Vector3(1.5, 0, 0))
	for i in 2:
		enemy.hurtbox.take_hit(1.0, player.global_position)
		await wait_seconds(0.5)
	assert_false(SafeZone.covers(get_tree(), enemy.global_position), "knocked into town")


func test_boss_plays_its_attack_clips() -> void:
	_stub_player(Vector3(30, 0, 0))
	var boss: ArenaBoss = await _spawn(BOSS, Vector3.ZERO)
	assert_false(boss.attacks.is_empty())
	for attack in boss.attacks:
		boss.use_attack(attack)
		boss.state_machine.change_state(&"Attack")
		await wait_physics_frames(2)
		assert_eq(String(boss.anim_player.current_animation), String(attack.anim))
		boss.state_machine.change_state(&"Idle")
		await wait_physics_frames(2)


func test_boss_dies_with_its_death_clip() -> void:
	_stub_player(Vector3(30, 0, 0))
	var boss: Boss = await _spawn(BOSS, Vector3.ZERO)
	boss.state_machine.change_state(&"Dead")
	await wait_physics_frames(2)
	assert_ne(boss.death_anim, &"")
	assert_eq(String(boss.anim_player.current_animation), String(boss.death_anim))


func test_boss_charge_cooldown_waits_out_pause() -> void:
	_stub_player(Vector3(30, 0, 0))
	var boss: Boss = await _spawn(BOSS, Vector3.ZERO)
	boss.charge_cooldown = 0.3
	boss.start_charge_cooldown()
	get_tree().paused = true
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.6)
	get_tree().paused = false
	assert_false(boss.can_charge(), "cooldown ran while paused")
	await wait_seconds(0.5)
	assert_true(boss.can_charge())


func test_talking_while_dead_still_respawns() -> void:
	var player := await _real_player()
	var full := player.stats.get_stat(StatNames.MAX_HEALTH)
	player.stats.take_damage(full)
	assert_eq(_state(player.state_machine), &"Dead")
	player.enter_dialogue()
	player.exit_dialogue()
	await wait_seconds(player.death_linger + 0.5)
	assert_eq(player.stats.current_health, full)


func test_empty_stamina_block_does_not_flicker() -> void:
	var player := await _real_player()
	player.stats.stamina_regen_enabled = false
	player.stats.set_current(player.stats.current_health, 0.0)
	_block_entries = 0
	player.state_machine.state_changed.connect(_count_block)
	Input.action_press(&"block")
	await wait_physics_frames(30)
	Input.action_release(&"block")
	assert_eq(_block_entries, 0)


func _count_block(_from: State, to: State) -> void:
	if to.name == &"Block":
		_block_entries += 1


func test_block_still_works_with_stamina() -> void:
	var player := await _real_player()
	Input.action_press(&"block")
	await wait_physics_frames(5)
	assert_eq(_state(player.state_machine), &"Block")
	Input.action_release(&"block")


func test_block_without_shield_never_parries() -> void:
	var player := await _real_player()
	assert_null(player.equipment.get_equipped(&"left_hand"))
	player.set_blocking(true)
	assert_false(player.is_parry_open())
	player.set_blocking(false)


func _blocking_with(id: StringName) -> Player:
	var player := await _real_player()
	Fixtures.equip(player, id)
	assert_true(player.equipment.is_equipped(Items.get_item(id) as EquipmentData), "equipped")
	Input.action_press(&"block")
	await wait_physics_frames(5)
	assert_eq(_state(player.state_machine), &"Block")
	return player


func _health_lost(player: Player, unblockable := false) -> float:
	var before := player.stats.current_health
	player.hurtbox.take_hit(20.0, player.global_position + Vector3.FORWARD, unblockable)
	return before - player.stats.current_health


func test_two_hander_can_block() -> void:
	var player := await _blocking_with(&"axe")
	await wait_physics_frames(10)
	assert_eq(_state(player.state_machine), &"Block", "stays in block")
	assert_true(player.is_blocking)


func test_two_hander_block_lets_most_damage_through() -> void:
	var player := await _blocking_with(&"katana")
	assert_almost_eq(_health_lost(player), 15.0, 0.001)
	await wait_physics_frames(2)
	assert_eq(_state(player.state_machine), &"Block", "guard held")


func test_two_hander_never_parries() -> void:
	var player := await _blocking_with(&"oni_club")
	assert_eq(player.parry_window(), 0.0)
	assert_false(player.hurtbox.parry_active)
	assert_false(player.hurtbox.take_hit(20.0, player.global_position + Vector3.FORWARD), "parried")


func test_two_hander_block_does_not_stop_unblockable() -> void:
	var player := await _blocking_with(&"axe")
	assert_almost_eq(_health_lost(player, true), 20.0, 0.001)
	await wait_physics_frames(2)
	assert_eq(_state(player.state_machine), &"Hurt")


func test_shield_block_unchanged() -> void:
	var player := await _blocking_with(&"shield")
	assert_true(player.hurtbox.take_hit(20.0, player.global_position + Vector3.FORWARD), "parried")
	await wait_seconds(player.parry_window() + 0.1)
	assert_almost_eq(_health_lost(player), 9.0, 0.001)


func test_queued_combo_does_not_swing_food() -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	slots[15] = {"id": String(RICE), "count": 3}
	Inventory.load_state({"slots": slots})
	var player := await _real_player()
	player.stats.stamina_regen_enabled = false
	var full := player.stats.current_stamina
	var press := InputEventAction.new()
	press.action = &"attack"
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	await wait_physics_frames(2)
	assert_eq(_state(player.state_machine), &"Attack")
	var release := InputEventAction.new()
	release.action = &"attack"
	Input.parse_input_event(release)
	await wait_physics_frames(1)
	Input.parse_input_event(press)
	await wait_physics_frames(1)
	Input.parse_input_event(release)
	player.equip(RICE)
	assert_true(player.holds_food())
	await wait_seconds(0.8)
	assert_eq(player.stats.current_stamina, full - player.attack_stamina_cost, "one swing only")


func test_jump_press_works() -> void:
	var player := await _real_player()
	await _press(&"jump")
	assert_gt(player.global_position.y, 0.1, "jumped")


func test_jump_ignores_press_handled_by_ui() -> void:
	var player := await _real_player()
	add_child_autofree(Swallow.new())
	await _press(&"jump")
	await wait_physics_frames(5)
	assert_lt(player.global_position.y, 0.1, "jumped on a handled press")


func test_attack_press_swings() -> void:
	var player := await _real_player()
	await _press(&"attack")
	assert_eq(_state(player.state_machine), &"Attack")


func test_attack_ignores_press_handled_by_ui() -> void:
	var player := await _real_player()
	var swallow: Swallow = add_child_autofree(Swallow.new())
	swallow.action = &"attack"
	var full := player.stats.current_stamina
	await _press(&"attack")
	assert_ne(_state(player.state_machine), &"Attack", "swung on a handled press")
	assert_eq(player.stats.current_stamina, full, "no stamina spent")


func test_attack_press_mid_swing_queues_the_next() -> void:
	var player := await _real_player()
	player.stats.stamina_regen_enabled = false
	var full := player.stats.current_stamina
	await _press(&"attack")
	assert_eq(_state(player.state_machine), &"Attack")
	await _press(&"attack")
	await wait_seconds(player.attack_duration)
	assert_eq(player.stats.current_stamina, full - 2.0 * player.swing_stamina_cost(), "second swing ran")


func _lock_target() -> void:
	var target := _add_box(Vector3(0, 0.5, -4), Vector3(0.6, 1, 0.6))
	target.add_to_group(LockOnComponent.GROUP)


func test_lock_on_works_while_alive() -> void:
	var player := await _real_player()
	_lock_target()
	await _press(&"lock_on")
	assert_true(player.lock_on.is_locked())


func test_lock_on_ignored_while_dead() -> void:
	var player := await _real_player()
	_lock_target()
	player.stats.take_damage(player.stats.get_stat(StatNames.MAX_HEALTH))
	await _press(&"lock_on")
	assert_false(player.lock_on.is_locked())
