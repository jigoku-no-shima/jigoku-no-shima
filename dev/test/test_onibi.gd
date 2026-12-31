extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const FIREBALL := preload("res://characters/enemies/onibi/fireball.tscn")
const MAP := preload("res://levels/map/map.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const GOZU_ARENA := Vector2(300.0, 200.0)
const GOZU_ARENA_RADIUS := 16.5
const CAVE_SHRINE := Vector2(346.5, 218.6)

var _root: Node3D
var _player: Player


func before_each() -> void:
	await wait_physics_frames(2)
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)


func _add_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)


func _spawn(at: Vector3) -> Enemy:
	var onibi: Enemy = ONIBI.instantiate()
	onibi.position = at
	onibi.set(&"volley_weights", Vector3.RIGHT)
	onibi.set(&"aim_error", 0.0)
	_root.add_child(onibi)
	return onibi


func _fireballs() -> Array:
	return _root.get_children().filter(func(node: Node) -> bool: return node is HitboxComponent)


func _sparks() -> Array:
	return _root.get_children().filter(func(node: Node) -> bool: return node is Sparks)


func _wait_for(cond: Callable, seconds: float) -> bool:
	return await Fixtures.wait_for(get_tree(), cond, seconds)


func _hurt() -> bool:
	return _player.stats.current_health < _player.stats.get_stat(StatNames.MAX_HEALTH)


func test_onibi_backs_away_when_too_close() -> void:
	var onibi := _spawn(Vector3(0, 0, -3))
	await wait_physics_frames(2)
	var start := onibi.distance_to_player()
	await wait_seconds(2.0)
	assert_lt(start, 4.0, "started too close")
	assert_gt(onibi.distance_to_player(), 4.5)


func test_onibi_shoots_from_range() -> void:
	_spawn(Vector3(0, 0, -8))
	assert_true(await _wait_for(_hurt, 5.0), "a fireball landed")
	assert_eq(_player.stats.current_health, 88.0)


func test_parry_pops_the_fireball_in_sparks() -> void:
	_player.hurtbox.parry_active = true
	var onibi := _spawn(Vector3(0, 0, -8))
	await wait_physics_frames(2)
	onibi.state_machine.set_physics_process(false)
	onibi.shoot()
	assert_eq(_fireballs().size(), 1, "one fireball fired")
	assert_true(await _wait_for(func() -> bool: return _fireballs().is_empty(), 3.0), "fireball gone")
	assert_false(_hurt())
	await wait_process_frames(2)
	assert_eq(_sparks().size(), 1, "the fireball burst into sparks")


func test_wall_stops_the_fireball() -> void:
	_add_box(Vector3(0, 2, -4), Vector3(6, 4, 0.5))
	var onibi := _spawn(Vector3(0, 0, -8))
	await wait_physics_frames(2)
	onibi.state_machine.set_physics_process(false)
	onibi.shoot()
	assert_eq(_fireballs().size(), 1)
	assert_true(await _wait_for(func() -> bool: return _fireballs().is_empty(), 3.0), "fireball gone")
	assert_false(_hurt())


func test_fireball_still_lands_after_its_onibi_dies() -> void:
	var onibi := _spawn(Vector3(0, 0, -8))
	await wait_physics_frames(2)
	onibi.state_machine.set_physics_process(false)
	onibi.shoot()
	onibi.free()
	assert_true(await _wait_for(_hurt, 3.0), "a fireball landed")
	assert_eq(_player.stats.current_health, 88.0)


func test_windup_grows_and_brightens_the_flame() -> void:
	var onibi := _spawn(Vector3(0, 0, -30))
	await wait_process_frames(2)
	var light := onibi.get_node("Flame/Light") as OmniLight3D
	var flame := onibi.get_node("Flame") as Node3D
	var rest := light.light_energy
	onibi.set_windup(1.0)
	await wait_process_frames(2)
	assert_almost_eq(flame.scale.x, 1.0 + onibi.windup_grow, 0.001)
	assert_almost_eq(light.light_energy, rest * onibi.windup_glow, 0.001)
	onibi.set_windup(0.0)
	await wait_process_frames(2)
	assert_almost_eq(light.light_energy, rest, 0.001)


func test_a_hit_flickers_the_light() -> void:
	var onibi := _spawn(Vector3(0, 0, -30))
	await wait_process_frames(2)
	var light := onibi.get_node("Flame/Light") as OmniLight3D
	var rest := light.light_energy
	onibi.hurtbox.take_hit(1.0, _player.global_position)
	var seen: Array[float] = []
	for i in 6:
		await wait_process_frames(1)
		seen.append(light.light_energy)
	assert_true(seen.any(func(e: float) -> bool: return absf(e - rest) > 0.01), "light flickered: %s" % [seen])


func test_death_snuffs_the_flame_and_bursts_embers() -> void:
	var onibi := _spawn(Vector3(0, 0, -30))
	await wait_process_frames(2)
	var light := onibi.get_node("Flame/Light") as OmniLight3D
	var flame := onibi.get_node("Flame") as Node3D
	var rest := light.light_energy
	onibi.hurtbox.take_hit(1000.0, _player.global_position)
	await wait_seconds(onibi.death_pop_delay * 0.85)
	assert_true(is_instance_valid(onibi), "still fading")
	if is_instance_valid(onibi):
		assert_lt(flame.scale.x, 0.9, "flame shrinking")
		assert_lt(light.light_energy, rest, "light fading")
	assert_gt(_sparks().size(), 0, "embers burst")
	assert_true(await _wait_for(_no_enemies, 2.0), "onibi removed")


func _no_enemies() -> bool:
	return not _root.get_children().any(func(node: Node) -> bool: return node is Enemy)


func test_onibi_rewards_and_targets_only_the_player() -> void:
	var onibi: Enemy = ONIBI.instantiate()
	assert_eq(onibi.coin_reward, 8)
	assert_eq(onibi.drop_item_id, &"onibi_ember")
	assert_eq(onibi.drop_chance, 0.5)
	assert_eq(onibi.aggro_range, 12.0)
	assert_false(onibi.can_target_escorts())
	assert_eq((onibi.get_node("StatsComponent") as StatsComponent).base_stats.max_health, 15.0)
	onibi.free()


func test_ember_item_is_in_the_catalog() -> void:
	assert_true(Items.exists(&"onibi_ember"))
	var item := Items.get_item(&"onibi_ember")
	assert_not_null(item.icon)
	assert_eq(item.category, Items.get_item(&"gaki_tooth").category, "a loot item like the gaki tooth")


func test_lights_cast_no_shadows() -> void:
	var onibi: Enemy = ONIBI.instantiate()
	var fireball: Node3D = FIREBALL.instantiate()
	assert_false((onibi.get_node("Flame/Light") as Light3D).shadow_enabled)
	assert_false((fireball.get_node("Light") as Light3D).shadow_enabled)
	onibi.free()
	fireball.free()


func test_map_places_eight_onibi_clear_of_gozu_and_the_shrine() -> void:
	var state := MAP.get_state()
	var found := 0
	var lamps := 0
	for i in state.get_node_count():
		var path := str(state.get_node_path(i))
		var parent := str(state.get_node_path(i, true))
		if parent == "./Cave/Onibi":
			lamps += 1
		if parent != "./Enemies/Onibi":
			continue
		var instance := state.get_node_instance(i)
		assert_not_null(instance, "%s is an instance" % path)
		if instance != null:
			assert_eq(instance.resource_path, ONIBI.resource_path)
		var spot := Vector3.ZERO
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == &"transform":
				spot = (state.get_node_property_value(i, p) as Transform3D).origin
		var flat := Vector2(spot.x, spot.z)
		assert_gt(flat.distance_to(GOZU_ARENA), GOZU_ARENA_RADIUS, "%s outside Gozu's arena" % path)
		assert_gt(flat.distance_to(CAVE_SHRINE), 15.0, "%s clear of the cave shrine" % path)
		found += 1
	assert_eq(found, 8, "eight hostile onibi")
	assert_eq(lamps, 15, "the fifteen lamp onibi stay")
