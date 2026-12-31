extends GutTest

const PROP_BARRIER := preload("res://systems/combat/prop_barrier.tscn")
const FIRE_BARRIER := preload("res://systems/combat/fire_barrier.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const THORNS := preload("res://assets/forest/arena_thorns.tscn")
const ARENAS := ["BossTriggerRoom", "Pass/MezuArena", "Cave/GozuArena", "Summit/EnmaArena"]
const RADIUS := 8.0


class StubBoss extends Node3D:
	var fighting := false
	var holding := false
	var state_machine := Node.new()

	func _init() -> void:
		add_child(state_machine)

	func is_fighting() -> bool:
		return fighting

	func holds_player() -> bool:
		return holding


var _root: Node3D
var _boss: StubBoss
var _arena: Area3D

var _rise := AudioStreamGenerator.new()
var _lower := AudioStreamGenerator.new()
var _loop := AudioStreamGenerator.new()


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_boss = StubBoss.new()
	_root.add_child(_boss)
	_arena = Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS - 1.5
	cylinder.height = 6.0
	shape.shape = cylinder
	shape.position = Vector3(0, 2, 0)
	_arena.add_child(shape)
	_root.add_child(_arena)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_body)


func _add_props() -> PropBarrier:
	var barrier: PropBarrier = PROP_BARRIER.instantiate()
	barrier.boss = _boss
	barrier.radius = RADIUS
	barrier.piece = THORNS
	_arena.add_child(barrier)
	await wait_physics_frames(4)
	return barrier


func _add_fire() -> FireBarrier:
	var barrier: FireBarrier = FIRE_BARRIER.instantiate()
	barrier.boss = _boss
	barrier.radius = RADIUS
	_arena.add_child(barrier)
	await wait_physics_frames(4)
	return barrier


func _wall_enabled(barrier: ArenaBarrier) -> bool:
	for shape: CollisionShape3D in barrier.get_node(^"Wall").get_children():
		if shape.disabled:
			return false
	return true


func test_builds_a_closed_wall_the_camera_ignores() -> void:
	var barrier := await _add_fire()
	var wall := barrier.get_node(^"Wall") as StaticBody3D
	assert_true(wall.is_in_group(&"camera_ignore"))
	assert_eq(wall.get_child_count(), ArenaBarrier.WALL_SEGMENTS)
	assert_false(_wall_enabled(barrier), "Down until a fight")
	for shape: CollisionShape3D in wall.get_children():
		var box := shape.shape as BoxShape3D
		var out := Vector2(shape.global_position.x, shape.global_position.z).length()
		assert_almost_eq(out - box.size.z * 0.5, barrier.wall_face(), 0.05)
		assert_gt(shape.global_position.y + box.size.y * 0.5, ArenaBarrier.WALL_HEIGHT - 0.2, "Tall enough to stop a hat jump")


func test_wall_rises_while_boss_holds_player_then_drops() -> void:
	var barrier := await _add_fire()
	_boss.fighting = true
	await wait_physics_frames(3)
	assert_false(barrier.is_up(), "A fight the player is not in leaves it down")
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(barrier.is_up())
	assert_true(_wall_enabled(barrier))
	_boss.holding = false
	await wait_physics_frames(3)
	assert_false(barrier.is_up())
	assert_false(_wall_enabled(barrier))


func test_drops_when_boss_is_gone() -> void:
	var barrier := await _add_fire()
	_boss.fighting = true
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(barrier.is_up())
	_boss.queue_free()
	await wait_physics_frames(3)
	assert_false(barrier.is_up())
	assert_false(_wall_enabled(barrier))
	assert_true(is_instance_valid(barrier))


func test_no_wall_when_the_boss_was_already_beaten() -> void:
	var barrier: FireBarrier = FIRE_BARRIER.instantiate()
	barrier.boss = _boss
	_arena.add_child(barrier)
	_boss.free()
	await wait_physics_frames(4)
	assert_false(is_instance_valid(barrier))


func test_fire_rises_and_falls() -> void:
	var barrier := await _add_fire()
	var flames := barrier.get_child(0) as MeshInstance3D
	var mat := flames.material_override as ShaderMaterial
	assert_almost_eq(float(mat.get_shader_parameter(&"rise")), 0.0, 0.001)
	_boss.fighting = true
	_boss.holding = true
	await wait_seconds(1.0)
	assert_almost_eq(float(mat.get_shader_parameter(&"rise")), 1.0, 0.01)
	_boss.holding = false
	await wait_seconds(1.3)
	assert_almost_eq(float(mat.get_shader_parameter(&"rise")), 0.0, 0.01)


func test_props_stand_on_the_ground_only_while_up() -> void:
	var barrier := await _add_props()
	var pieces: Array[Node3D] = []
	for child in barrier.get_children():
		if child is Node3D and child.scene_file_path == THORNS.resource_path:
			pieces.append(child)
	assert_gt(pieces.size(), 10)
	for piece in pieces:
		assert_false(piece.visible)
		assert_lt(piece.global_position.y, -3.0)
	_boss.fighting = true
	_boss.holding = true
	await wait_seconds(0.8)
	for piece in pieces:
		assert_true(piece.visible)
		assert_almost_eq(piece.global_position.y, -0.1, 0.02)
		assert_almost_eq(Vector2(piece.global_position.x, piece.global_position.z).length(), RADIUS, 0.05)
	_boss.holding = false
	await wait_seconds(0.8)
	for piece in pieces:
		assert_lt(piece.global_position.y, -3.0)


func test_each_wall_plays_its_own_sounds() -> void:
	for scene: PackedScene in [PROP_BARRIER, FIRE_BARRIER]:
		var barrier: ArenaBarrier = scene.instantiate()
		barrier.boss = _boss
		barrier.radius = RADIUS
		if barrier is PropBarrier:
			(barrier as PropBarrier).piece = THORNS
		barrier.rise_sound = _rise
		barrier.lower_sound = _lower
		barrier.loop_sound = _loop
		_arena.add_child(barrier)
		await wait_physics_frames(4)
		assert_eq(barrier._audio.bus, &"SFX")
		assert_eq(barrier._loop_audio.bus, &"SFX")
		assert_false(barrier._loop_audio.playing, "quiet until a fight")
		_boss.fighting = true
		_boss.holding = true
		await wait_seconds(1.0)
		assert_eq(barrier._audio.stream, barrier.rise_sound)
		assert_true(barrier._loop_audio.playing)
		assert_almost_eq(barrier._loop_audio.volume_linear, 1.0, 0.01)
		_boss.holding = false
		await wait_seconds(1.0)
		assert_eq(barrier._audio.stream, barrier.lower_sound)
		assert_false(barrier._loop_audio.playing, "loop fades out")
		barrier.free()


func test_prop_wall_keeps_the_player_off_the_thorns() -> void:
	var barrier := await _add_props()
	assert_lt(barrier.wall_face(), RADIUS - 1.0)


func _view(eye_at: Vector3, player_at: Vector3) -> void:
	var player := Node3D.new()
	player.add_to_group(&"player")
	_root.add_child(player)
	player.global_position = player_at
	var eye := Camera3D.new()
	_root.add_child(eye)
	eye.look_at_from_position(eye_at, player_at)
	eye.current = true
	_boss.fighting = true
	_boss.holding = true


func _add_wall(rope_posts: bool) -> PropBarrier:
	var barrier: PropBarrier = PROP_BARRIER.instantiate()
	barrier.boss = _boss
	barrier.radius = RADIUS
	barrier.rope_posts = rope_posts
	barrier.piece = load("res://assets/pass/rope_stone_b.glb") if rope_posts else THORNS
	_arena.add_child(barrier)
	await wait_physics_frames(4)
	return barrier


func _clearness(barrier: PropBarrier) -> Array[float]:
	var found: Array[float] = []
	for piece in barrier._pieces:
		var most := 0.0
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			most = maxf(most, mesh.transparency)
		found.append(most)
	return found


func test_a_piece_between_the_camera_and_the_player_turns_see_through(rope_posts: bool = use_parameters([true, false])) -> void:
	var barrier := await _add_wall(rope_posts)
	_view(Vector3(0, 1.7, RADIUS + 2.0), Vector3(0, 1, RADIUS - 1.2))
	await wait_seconds(0.8)
	var clear := _clearness(barrier)
	assert_almost_eq(clear[0], PropBarrier.VEIL_CLEAR, 0.01, "the piece in front of the camera")
	assert_gt(clear.count(0.0), clear.size() - 4, "the rest of the wall stays solid")
	assert_true(_wall_enabled(barrier), "the wall still blocks")


func test_the_wall_behind_the_player_stays_solid(rope_posts: bool = use_parameters([true, false])) -> void:
	var barrier := await _add_wall(rope_posts)
	_view(Vector3(0, 1.7, barrier.wall_face() - 3.4), Vector3(0, 1, barrier.wall_face() - 0.35))
	await wait_seconds(0.8)
	assert_true(barrier.is_up())
	assert_eq(_clearness(barrier).max(), 0.0)


func _add_intro_shot(barrier: ArenaBarrier) -> Cutscene:
	var shot := Marker3D.new()
	shot.name = "Shot"
	barrier.add_child(shot)
	var eye := Camera3D.new()
	_root.add_child(eye)
	eye.position = Vector3(0, 3, 6)
	eye.current = true
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	return cutscene


func test_first_fight_plays_an_intro_and_a_retry_does_not() -> void:
	var barrier := await _add_props()
	var cutscene := _add_intro_shot(barrier)
	Engine.time_scale = 4.0
	_boss.fighting = true
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(_wall_enabled(barrier), "wall shuts before the camera moves")
	assert_true(cutscene.is_waiting())
	assert_eq(_boss.state_machine.process_mode, Node.PROCESS_MODE_DISABLED, "boss waits")
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return barrier._pieces[0].visible, 6.0), "rises while the game is paused")
	assert_true(get_tree().paused)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _boss.state_machine.process_mode == Node.PROCESS_MODE_INHERIT, 2.0), "boss moves again")
	assert_eq(barrier.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_almost_eq(barrier._pieces[0].position.y, barrier._base[0], 0.02, "fully up at the end")
	_boss.holding = false
	await wait_physics_frames(3)
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(barrier.is_up())
	assert_false(cutscene.is_waiting() or cutscene.is_playing(), "no second intro")


func test_boss_turns_smoothly_to_the_player_in_the_intro() -> void:
	var player := Node3D.new()
	player.position = Vector3(-4, 0, 4)
	player.add_to_group(&"player")
	_root.add_child(player)
	var barrier := await _add_props()
	var cutscene := _add_intro_shot(barrier)
	var facing := atan2(4.0, -4.0)
	_boss.rotation.y = facing + PI * 0.9
	Engine.time_scale = 4.0
	_boss.fighting = true
	_boss.holding = true
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	var fastest := 0.0
	var last := _boss.rotation.y
	while cutscene.is_playing():
		var delta := get_process_delta_time()
		await get_tree().process_frame
		fastest = maxf(fastest, absf(angle_difference(last, _boss.rotation.y)) / delta)
		last = _boss.rotation.y
	assert_almost_eq(angle_difference(_boss.rotation.y, facing), 0.0, 0.01, "faces the player")
	assert_lt(fastest, 8.0, "no snap")


func test_leaving_before_the_intro_starts_cancels_it() -> void:
	var barrier := await _add_props()
	var cutscene := _add_intro_shot(barrier)
	_boss.fighting = true
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(cutscene.is_waiting())
	_boss.holding = false
	await wait_physics_frames(3)
	assert_false(cutscene.is_waiting())
	assert_false(_wall_enabled(barrier))
	assert_eq(_boss.state_machine.process_mode, Node.PROCESS_MODE_INHERIT)
	_boss.holding = true
	await wait_physics_frames(3)
	assert_true(cutscene.is_waiting(), "still plays on the next try")


func test_every_map_arena_fits_inside_its_wall() -> void:
	var map: Node = load("res://levels/map/map.tscn").instantiate()
	for path: String in ARENAS:
		var arena: Node = map.get_node(path)
		var barrier := arena.get_node(^"Barrier") as ArenaBarrier
		var area := 0.0
		for child in arena.get_children():
			if child is CollisionShape3D and (child as CollisionShape3D).shape is CylinderShape3D:
				area = ((child as CollisionShape3D).shape as CylinderShape3D).radius
		assert_gt(area, 0.0, path)
		assert_lt(area, barrier.wall_face() - 0.35, "%s: the player can stand inside the wall's face" % path)
		var farthest := barrier.wall_face() / cos(PI / 48.0) - 0.3
		assert_gt(area + Boss.EDGE_SLACK, farthest, "%s: a player against the wall counts as gone" % path)
		var shot := barrier.get_node(^"Shot") as Marker3D
		assert_lt(Vector2(shot.position.x, shot.position.z).length(), barrier.wall_face(), "%s: intro camera inside the ring" % path)
	map.free()


func test_the_stones_wear_the_paint_of_the_placed_ones() -> void:
	var barrier := await _add_wall(true)
	var post := barrier._pieces[0].get_child(0) as MeshInstance3D
	var paint: ShaderMaterial = load("res://assets/village/paint/village_stone.tres")
	var look := post.mesh.surface_get_material(0) as ShaderMaterial
	assert_eq(look.get_shader_parameter(&"tint"), paint.get_shader_parameter(&"tint"))
	assert_true(look.shader.code.contains("depth_draw_always"), "no holes while see-through")


func test_ropes_between_the_stones_hang_in_the_wind() -> void:
	var barrier := await _add_wall(true)
	var rope := barrier._pieces[0].get_child(1) as MeshInstance3D
	assert_eq((rope.get_active_material(0) as ShaderMaterial).shader.resource_path.get_file(), "cloth_veil.gdshader")
	var papers := rope.get_child(0) as MeshInstance3D
	assert_gt((papers.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"drop"), 0.2)
