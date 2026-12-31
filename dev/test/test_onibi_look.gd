extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const EYE_SURFACE := 2

var _root: Node3D
var _player: Player


func before_each() -> void:
	await wait_physics_frames(2)
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -0.5
	_root.add_child(body)
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)


func _spawn(at: Vector3) -> Enemy:
	var onibi: Enemy = ONIBI.instantiate()
	onibi.position = at
	_root.add_child(onibi)
	return onibi


func _eye_angle(onibi: Enemy) -> float:
	var model := onibi.get_node(^"Flame/Model") as Node3D
	var source := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var points: PackedVector3Array = source.mesh.surface_get_arrays(EYE_SURFACE)[Mesh.ARRAY_VERTEX]
	var middle := Vector3.ZERO
	for point in points:
		middle += point / points.size()
	var look := source.global_basis * Vector3(0.0, 0.0, middle.z)
	var to_player := _player.global_position - onibi.global_position
	return rad_to_deg(Vector2(look.x, look.z).angle_to(Vector2(to_player.x, to_player.z)))


func test_eyes_face_the_player_when_it_shoots() -> void:
	for at: Vector3 in [Vector3(0, 0, -8), Vector3(6, 0, 5)]:
		var onibi := _spawn(at)
		await wait_physics_frames(2)
		onibi.state_machine.change_state(&"Attack")
		await wait_seconds(onibi.attack_hit_start)
		var angle := _eye_angle(onibi)
		gut.p("eyes are %.1f degrees off the player from %s" % [angle, at])
		assert_lt(absf(angle), 15.0)
		onibi.free()


func _leftovers() -> Array:
	return _root.get_children().filter(func(node: Node) -> bool: return node != _player and not node is StaticBody3D)


func _clear(seconds: float) -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return _leftovers().is_empty(), seconds)


func test_nothing_is_left_after_a_shot_and_a_death() -> void:
	var onibi := _spawn(Vector3(0, 0, -5))
	await wait_physics_frames(2)
	onibi.state_machine.set_physics_process(false)
	onibi.shoot()
	await wait_seconds(0.2)
	onibi.state_machine.set_physics_process(true)
	onibi.hurtbox.take_hit(1000.0, _player.global_position)
	assert_true(await _clear(6.0), "left over: %s" % [_leftovers()])


func test_freeing_mid_effect_is_clean() -> void:
	var onibi := _spawn(Vector3(0, 0, -5))
	await wait_physics_frames(2)
	onibi.state_machine.change_state(&"Attack")
	await wait_seconds(0.4)
	onibi.free()
	onibi = _spawn(Vector3(0, 0, -5))
	await wait_physics_frames(2)
	onibi.state_machine.set_physics_process(false)
	onibi.shoot()
	await wait_seconds(0.1)
	for node in _root.get_children():
		if node is HitboxComponent:
			node.free()
	onibi.hurtbox.take_hit(1000.0, _player.global_position)
	await wait_seconds(0.2)
	onibi.free()
	assert_true(await _clear(4.0), "left over: %s" % [_leftovers()])


func test_unloading_the_scene_mid_death_is_clean() -> void:
	var place := Node3D.new()
	_root.add_child(place)
	var onibi: Enemy = ONIBI.instantiate()
	place.add_child(onibi)
	onibi.global_position = Vector3(0, 0, -5)
	await wait_physics_frames(2)
	onibi.shoot()
	onibi.hurtbox.take_hit(1000.0, _player.global_position)
	await wait_seconds(0.3)
	place.free()
	await wait_process_frames(3)
	assert_true(_leftovers().is_empty())


func test_it_respawns_with_its_normal_look() -> void:
	var nest := EnemyRespawner.new()
	nest.respawn_delay = 0.8
	nest.min_player_distance = 0.0
	var first: Enemy = ONIBI.instantiate()
	first.position = Vector3(0, 0, -30)
	nest.add_child(first)
	_root.add_child(nest)
	await wait_process_frames(3)
	var before := _state_of(first)
	first.hurtbox.take_hit(1000.0, _player.global_position)
	await wait_seconds(0.4)
	assert_ne(_state_of(first), before, "death changes the look")
	var back := func() -> bool: return nest.get_children().any(func(node: Node) -> bool: return node is Enemy and node.is_alive())
	assert_true(await Fixtures.wait_for(get_tree(), back, 4.0), "it came back")
	await wait_process_frames(3)
	var second: Enemy = nest.get_children().filter(func(node: Node) -> bool: return node is Enemy)[0]
	assert_eq(_state_of(second), before)


func _state_of(onibi: Enemy) -> Array:
	var flame := onibi.get_node(^"Flame") as Node3D
	var state: Array = [flame.scale, (flame.get_node(^"Light") as Light3D).light_energy]
	for node in flame.find_children("*", "GeometryInstance3D", true, false):
		var look := (node as GeometryInstance3D).material_override
		if look is ShaderMaterial:
			state.append([look.get_shader_parameter(&"heat"), look.get_shader_parameter(&"rise"), look.get_shader_parameter(&"width")])
		elif look is StandardMaterial3D:
			state.append(look.albedo_color)
	return state
