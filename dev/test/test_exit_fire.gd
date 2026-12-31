extends GutTest

const EXIT_FIRE := preload("res://levels/map/exit_fire.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const GAME_SCENE := preload("res://game.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const FIRE := ^"Map/Cave/ExitFire"
const GOZU_KEY := "Map/Cave/Gozu"
const INSIDE := Vector3(0.0, 0.1, 6.0)

var _root: Node3D
var _game: Node
var _player: Player
var _boss: ArenaBoss
var _missions: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()


func before_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})
	_root = Node3D.new()
	add_child(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_root.add_child(body)


func after_each() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(_game):
		_game.free()
	_root.free()
	if Dialogue.active:
		Dialogue.hide_dialogue()
	get_tree().paused = false
	Missions.load_state({"active": []})
	Inventory.load_state({})


func after_all() -> void:
	Missions.load_state(_missions)


func _add_player(at: Vector3) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	_root.add_child(_player)


func _add_fire() -> Node3D:
	_boss = GOZU.instantiate()
	_boss.position = Vector3(0, 0, 40)
	_root.add_child(_boss)
	var fire := EXIT_FIRE.instantiate() as Node3D
	fire.boss = _boss
	_root.add_child(fire)
	return fire


func _add_cutscene() -> Cutscene:
	var cutscene := CUTSCENE.instantiate() as Cutscene
	_root.add_child(cutscene)
	return cutscene


func _blocked(x: float, y: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y, 4), Vector3(x, y, -4), 1)
	return not _root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _start_game() -> void:
	_game = GAME_SCENE.instantiate()
	add_child(_game)
	_player = _game.get_node(^"Map/Player")
	_boss = _game.get_node(NodePath(GOZU_KEY))


func test_blocks_the_whole_opening_while_gozu_lives() -> void:
	_add_player(INSIDE)
	var fire := _add_fire()
	await wait_physics_frames(3)
	assert_true(is_instance_valid(fire))
	for x: float in [-4.5, -2.0, 0.0, 2.0, 4.5]:
		for y: float in [0.2, 2.5, 5.0, 8.0]:
			assert_true(_blocked(x, y), "solid at %s, %s" % [x, y])


func test_player_cannot_walk_or_jump_through() -> void:
	_add_player(Vector3(0.0, 0.1, 3.0))
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_add_fire()
	await wait_physics_frames(3)
	for i in 90:
		_player.velocity = Vector3(0.0, 9.0 if i % 30 == 0 else _player.velocity.y - 0.3, -8.0)
		_player.move_and_slide()
		await get_tree().physics_frame
	assert_gt(_player.global_position.z, 0.5)
	assert_lt(_player.global_position.z, 1.5, "walked up to the fire")


func test_gone_without_a_scene_when_the_save_has_gozu_beaten() -> void:
	_add_player(INSIDE)
	var cutscene := _add_cutscene()
	var fire := _add_fire()
	_boss.remove_beaten()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(fire))
	assert_false(_blocked(0.0, 1.0))
	await wait_seconds(1.0)
	assert_false(cutscene.is_waiting() or cutscene.is_playing())


func test_gone_when_a_loaded_player_is_already_past_it() -> void:
	for at: Vector3 in [Vector3(0.0, 0.1, -2.0), Vector3(6.0, 0.1, -14.0), Vector3(13.5, 0.1, -20.0)]:
		_add_player(INSIDE)
		var fire := _add_fire()
		_player.global_position = at
		await wait_physics_frames(3)
		assert_false(is_instance_valid(fire), "gone with the player at %s" % at)
		_player.free()
		_boss.free()


func test_a_boss_reset_leaves_it_up() -> void:
	_add_player(INSIDE)
	var fire := _add_fire()
	await wait_physics_frames(3)
	_boss.reset_fight()
	await wait_physics_frames(3)
	assert_true(is_instance_valid(fire))
	assert_true(_blocked(0.0, 1.0))


func test_dies_away_in_a_scene_once_gozu_has_fallen() -> void:
	_add_player(INSIDE)
	var cutscene := _add_cutscene()
	var fire: WeakRef = weakref(_add_fire())
	await wait_physics_frames(3)
	Engine.time_scale = 4.0
	_boss.stats.take_damage(1000000.0)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 2.0), "his own last scene first")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 6.0))
	watch_signals(cutscene)
	assert_true(is_instance_valid(_boss) and not cutscene.is_waiting(), "not on the kill itself")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		if is_instance_valid(_boss):
			assert_false(cutscene.is_waiting() or cutscene.is_playing(), "waits for his body to go")
		return cutscene.is_playing(), 6.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 6.0))
	await wait_physics_frames(2)
	assert_false(_blocked(0.0, 1.0), "the way is clear")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return fire.get_ref() == null, 6.0), "cleans itself up")
	assert_signal_emit_count(cutscene, "finished", 1)
	assert_false(get_tree().paused)


func test_burns_out_without_a_cutscene_player() -> void:
	_add_player(INSIDE)
	var fire: WeakRef = weakref(_add_fire())
	await wait_physics_frames(3)
	Engine.time_scale = 4.0
	_boss.stats.take_damage(1000000.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return fire.get_ref() == null, 10.0))


func test_next_game_starts_with_a_full_fire() -> void:
	_add_player(INSIDE)
	var first := _add_fire()
	await wait_process_frames(2)
	first._heat = 0.0
	first._rise = 0.0
	first._process(0.0)
	var second := EXIT_FIRE.instantiate()
	for fire: MeshInstance3D in second.get_node(^"Fires").get_children():
		assert_eq((fire.material_override as ShaderMaterial).get_shader_parameter(&"rise"), 1.0)
	second.free()


func test_map_new_game_and_a_death_leave_it_up() -> void:
	_start_game()
	await wait_physics_frames(4)
	assert_true(_game.has_node(FIRE), "up on New Game")
	assert_eq(_game.get_node(FIRE).boss, _boss)
	Missions.load_state({"active": []})
	_player.stats.take_damage(1000000.0)
	assert_true(await Fixtures.wake_up(get_tree()))
	await wait_physics_frames(4)
	assert_true(_player.is_alive())
	assert_true(_game.has_node(FIRE), "still up after a death")
	assert_false((_game.get_node(FIRE).get_node(^"Wall/Shape") as CollisionShape3D).disabled)


func test_map_save_with_gozu_beaten_has_no_fire() -> void:
	_start_game()
	_game.get_node(^"WorldState").load_state({"beaten": [GOZU_KEY]})
	await wait_physics_frames(4)
	assert_false(_game.has_node(FIRE))
	var cutscene := _game.get_node(^"Cutscene") as Cutscene
	assert_false(cutscene.is_waiting() or cutscene.is_playing())


func test_map_saves_by_player_place() -> void:
	var places := {
		"cave shrine": [Vector3(346.5, 42.5, 216.5), true],
		"island room": [Vector3(245.0, 55.2, 165.0), true],
		"at the fire": [Vector3(216.5, 59.3, 162.6), true],
		"village side": [Vector3(389.0, 40.5, 262.0), true],
		"past the fire": [Vector3(209.5, 59.3, 158.0), false],
		"cave exit": [Vector3(205.0, 59.4, 143.5), false],
		"camp": [Vector3(229.0, 59.3, 134.0), false],
		"summit gate": [Vector3(313.0, 62.0, 101.0), false],
		"Enma": [Vector3(313.0, 62.6, 73.0), false],
	}
	_start_game()
	var fire := _game.get_node(FIRE) as Node3D
	await wait_physics_frames(3)
	for place: String in places:
		_player.global_position = places[place][0]
		assert_eq(fire.player_is_outside(), not places[place][1], place)


func test_map_scene_waits_for_the_popups_and_clears_the_way() -> void:
	_start_game()
	await wait_physics_frames(3)
	Missions.load_state({"active": ["warden"]})
	_player.global_position = Vector3(346.5, 42.5, 216.5)
	var cutscene := _game.get_node(^"Cutscene") as Cutscene
	await wait_physics_frames(3)
	Engine.time_scale = 4.0
	_boss.stats.take_damage(1000000.0)
	assert_true(await Fixtures.wait_for(get_tree(), Fixtures.popup_shown, 5.0), "Mission Complete shows")
	assert_eq(Fixtures.popup_kind(), "Mission Complete")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.5)
	assert_false(cutscene.is_playing(), "waits for it to end")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		Fixtures.close_popup()
		return cutscene.is_playing(), 10.0), "scene starts")
	assert_false(is_instance_valid(_boss), "after his body is gone")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 10.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _game.has_node(FIRE), 6.0))
	assert_true(_player.camera.current)


func _loaded_game() -> Node:
	var entered := func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == Save.GAME_SCENE and not Save.is_loading()
	assert_true(await Fixtures.wait_for(get_tree(), entered, 60), "game opened")
	for i in 4:
		await get_tree().process_frame
	return get_tree().current_scene


func _save_at(at: Vector3) -> void:
	(get_tree().get_first_node_in_group(&"player") as Player).global_position = at
	assert_true(Save.save_game())
	await _leave_game()


func _leave_game() -> void:
	Missions.load_state({"active": []})
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	get_tree().unload_current_scene()
	await get_tree().process_frame
	get_tree().paused = false


func test_real_saves() -> void:
	assert_true(Save.start_new_game(1))
	var game := await _loaded_game()
	assert_true(game.has_node(FIRE), "New Game has the fire")
	await _save_at(Vector3(229.0, 59.3, 134.0))
	assert_true(Save.start_slot(1))
	game = await _loaded_game()
	assert_true(game.has_node(NodePath(GOZU_KEY)))
	assert_false(game.has_node(FIRE), "saved at the camp with Gozu alive")
	await _save_at(Vector3(245.0, 55.2, 165.0))
	assert_true(Save.start_slot(1))
	game = await _loaded_game()
	assert_true(game.has_node(FIRE), "saved in the island room")
	game.get_node(^"WorldState")._on_beaten(GOZU_KEY)
	await _save_at(Vector3(245.0, 55.2, 165.0))
	assert_true(Save.start_slot(1))
	game = await _loaded_game()
	assert_false(game.has_node(NodePath(GOZU_KEY)))
	assert_false(game.has_node(FIRE), "saved with Gozu beaten")
	await _leave_game()
	Save.delete_slot(1)
	Save._slot = 0
