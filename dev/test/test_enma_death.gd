extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const ENMA := preload("res://characters/enemies/enma/enma.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const FIRE_BARRIER := preload("res://systems/combat/fire_barrier.tscn")
const ENDING := preload("res://ui/ending/ending.tscn")
const WORLD_STATE := preload("res://systems/world_state/world_state.tscn")
const MOOD := preload("res://levels/map/area_mood.gd")
const LAVA := preload("res://assets/summit/lava.tres")
const DEATH_SCREEN := preload("res://ui/death_screen/death_screen.tscn")
const Ash := preload("res://characters/enemies/enma/enma_ash.gd")
const FAST := 6.0

var _root: Node3D
var _player: Player
var _enma: EnmaBoss
var _lava: MeshInstance3D
var _glow: OmniLight3D
var _mood: Area3D
var _balance: int
var _missions: Dictionary


func before_all() -> void:
	_balance = Money.balance
	_missions = Missions.save_state()


func after_all() -> void:
	Money.set_balance(_balance)
	Missions.load_state(_missions)
	Inventory.load_state({})


func before_each() -> void:
	Inventory.load_state({})
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})
	_root = Node3D.new()
	add_child_autofree(_root)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_body)
	_add_summit()
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, -6)
	_root.add_child(_player)


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	assert_eq(Engine.time_scale, 1.0, "speed is normal once the scene is gone")
	assert_true(Missions.is_processing(), "popups can show once the scene is gone")
	Engine.time_scale = 1.0
	Missions.set_process(true)
	if Dialogue.active:
		Dialogue.hide_dialogue()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	get_tree().paused = false
	Missions.load_state({"active": []})


func _add_summit() -> void:
	var lava := Node3D.new()
	lava.name = "Lava"
	_root.add_child(lava)
	_lava = MeshInstance3D.new()
	_lava.mesh = PlaneMesh.new()
	_lava.material_override = LAVA
	lava.add_child(_lava)
	_glow = OmniLight3D.new()
	_glow.light_energy = 2.2
	lava.add_child(_glow)
	_mood = MOOD.new()
	_mood.name = "Mood"
	_root.add_child(_mood)


func _add_enma(arena: Area3D = null) -> void:
	_enma = ENMA.instantiate()
	_enma.name = "Enma"
	_enma.arena = arena
	_root.add_child(_enma)
	await wait_physics_frames(5)
	_enma.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _add_arena() -> Area3D:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 12.0
	cylinder.height = 8.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	return arena


func _kill() -> void:
	_enma.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	_enma.stats.take_damage(99999.0)


func _scene() -> Node:
	return _root.get_node_or_null(^"EnmaDeath")


func _speed_is_normal() -> bool:
	return Engine.time_scale == 1.0


func _popup_shown() -> bool:
	return Fixtures.popup_shown()


func _to_popup() -> void:
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0), "slow motion ended")
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), _popup_shown, 4.0), "popup shown")
	Engine.time_scale = 1.0


func _close_popups() -> void:
	var calm := [0]
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool:
		if _popup_shown():
			calm[0] = 0
			Fixtures.close_popup()
		else:
			calm[0] += 1
		return calm[0] > 4 and not Missions.has_popups(), 5.0), "popups closed")


func test_the_last_hit_slows_then_speed_returns() -> void:
	await _add_enma()
	_kill()
	assert_lt(Engine.time_scale, 0.5)
	assert_true(Missions.is_done(&"jigoku_no_shima"), "the win counts at once")
	assert_eq(Missions.active(), [&"the_truth"] as Array[StringName])
	var start := Time.get_ticks_msec()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	assert_between(Time.get_ticks_msec() - start, 500, 1300, "timed in real time")


func test_the_popup_waits_for_the_scene() -> void:
	await _add_enma()
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_enma), 3.0), "body gone")
	assert_false(_popup_shown(), "nothing covers the fall")
	assert_true(Missions.has_popups())
	assert_true(await Fixtures.wait_for(get_tree(), _popup_shown, 3.0))
	assert_eq(Fixtures.popup_kind(), "Mission Complete")
	Engine.time_scale = 1.0


func test_he_can_be_freed_midway() -> void:
	await _add_enma()
	_kill()
	await wait_process_frames(3)
	assert_lt(Engine.time_scale, 1.0)
	_enma.free()
	await _to_popup()


func test_leaving_midway_puts_everything_back() -> void:
	await _add_enma()
	_kill()
	await wait_process_frames(3)
	assert_lt(Engine.time_scale, 1.0)
	assert_false(Missions.is_processing())
	_root.free()
	assert_eq(Engine.time_scale, 1.0)
	assert_true(Missions.is_processing())


func test_a_pause_ends_the_slow_motion() -> void:
	await _add_enma()
	_kill()
	assert_lt(Engine.time_scale, 1.0)
	get_tree().paused = true
	assert_eq(Engine.time_scale, 1.0)
	get_tree().paused = false
	await wait_process_frames(3)
	assert_eq(Engine.time_scale, 1.0, "stays normal after the pause")


func test_the_player_can_die_on_the_same_hit(player_first: bool = use_parameters([true, false])) -> void:
	await _add_enma()
	if player_first:
		_player.stats.take_damage(99999.0)
	_kill()
	if not player_first:
		_player.stats.take_damage(99999.0)
	assert_false(_player.is_alive())
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	assert_true(await Fixtures.wait_for(get_tree(), _player.is_alive, 4.0), "respawned")
	await _to_popup()
	assert_true(Missions.is_done(&"jigoku_no_shima"))


func test_the_player_can_die_with_him_and_read_the_death_screen(player_first: bool = use_parameters([true, false])) -> void:
	_root.add_child(DEATH_SCREEN.instantiate())
	await _add_enma()
	if player_first:
		_player.stats.take_damage(99999.0)
	_kill()
	if not player_first:
		_player.stats.take_damage(99999.0)
	var screen := get_tree().get_first_node_in_group(&"death_screen")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return screen._waiting, 6.0), "button offered")
	assert_eq(Engine.time_scale, 1.0)
	assert_false(Dialogue.active)
	Engine.time_scale = FAST
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 2.0)
	Engine.time_scale = 1.0
	assert_true(screen._waiting)
	assert_not_null(_scene(), "his death waits too")
	assert_false(Dialogue.active)
	assert_true(await Fixtures.wake_up(get_tree()))
	await _to_popup()
	assert_true(Missions.is_done(&"jigoku_no_shima"))


func test_lava_and_sky_flare_then_settle() -> void:
	await _add_enma()
	var top: Color = _mood.sky_top
	var fog: float = _mood.fog_density
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _glow.light_energy > 5.0, 3.0), "lava flares")
	assert_gt(float(_lava.get_instance_shader_parameter(&"flare")), 0.5)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _mood.sky_top.g > 0.5, 3.0), "sky brightens")
	assert_true(await Fixtures.wait_for(get_tree(), _popup_shown, 3.0))
	await _close_popups()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _scene() == null, 6.0), "scene ends")
	Engine.time_scale = 1.0
	assert_eq(_mood.sky_top, top)
	assert_eq(_mood.fog_density, fog)
	assert_almost_eq(_glow.light_energy, 2.2, 0.001)
	assert_eq(float(_lava.get_instance_shader_parameter(&"flare")), 0.0)


func test_the_fire_wall_falls_after_he_lands() -> void:
	var arena := _add_arena()
	await _add_enma(arena)
	var barrier: ArenaBarrier = FIRE_BARRIER.instantiate()
	barrier.name = "Barrier"
	barrier.boss = _enma
	barrier.radius = 13.0
	arena.add_child(barrier)
	assert_true(await Fixtures.wait_for(get_tree(), barrier.is_up, 3.0), "wall up")
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	await wait_seconds(1.5)
	assert_true(barrier.is_up(), "still up while he falls")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not barrier.is_up(), 3.0), "falls after")
	assert_true(is_instance_valid(_enma), "while his body is still there")


func _ash() -> Node3D:
	for child in _root.get_children():
		if child.get_script() == Ash:
			return child
	return null


func test_he_burns_and_his_crown_stays_last() -> void:
	await _add_enma()
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	var ash := _ash()
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.look._lost, 3.0), "the stamp slips from his hand")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_enma), 3.0), "ash")
	assert_not_null(ash._crown)
	assert_true(ash._crown.visible, "the crown stays")
	assert_between(ash._crown.global_position.y, 0.05, 1.2, "on the ground")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not ash._crown.visible, 3.0), "then it goes too")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _ash() == null, 3.0), "nothing stays behind")
	Engine.time_scale = 1.0


func test_leaving_while_he_burns(seconds: float = use_parameters([2.2, 5.2, 8.0])) -> void:
	await _add_enma()
	var world := WORLD_STATE.instantiate()
	_root.add_child(world)
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), _speed_is_normal, 2.0))
	Engine.time_scale = FAST
	await wait_seconds(seconds)
	Engine.time_scale = 1.0
	assert_eq(world.save_state()["beaten"], ["Enma"] as Array[String])
	assert_true("jigoku_no_shima" in Missions.save_state()["done"])
	_root.free()
	await wait_process_frames(3)
	assert_eq(Engine.time_scale, 1.0)
	assert_true(Missions.is_processing())


func test_a_loaded_win_plays_nothing() -> void:
	await _add_enma()
	var world := WORLD_STATE.instantiate()
	_root.add_child(world)
	Missions.load_state({"active": ["the_truth"], "done": ["jigoku_no_shima"]})
	world.load_state({"beaten": ["Enma"]})
	await wait_process_frames(3)
	assert_false(is_instance_valid(_enma), "he is gone")
	assert_null(_scene())
	assert_eq(Engine.time_scale, 1.0)
	assert_almost_eq(_glow.light_energy, 2.2, 0.001)
	assert_false(Dialogue.active)


func test_his_death_is_saved_at_once() -> void:
	await _add_enma()
	var world := WORLD_STATE.instantiate()
	_root.add_child(world)
	_kill()
	assert_eq(world.save_state()["beaten"], ["Enma"] as Array[String])
	assert_true("jigoku_no_shima" in Missions.save_state()["done"])


func test_lantern_night_still_follows() -> void:
	var ending := ENDING.instantiate()
	_root.add_child(ending)
	await _add_enma()
	_kill()
	await _to_popup()
	await _close_popups()
	assert_false(ending.get_node(^"Screen").visible, "not before Kazuo")
	Missions.talked_to(&"kazuo")
	await _close_popups()
	assert_eq(Missions.active(), [&"lantern_night"] as Array[StringName])
	assert_false(ending.get_node(^"Screen").visible, "the title waits for the lanterns")


func test_the_map_still_has_what_the_scene_looks_for() -> void:
	var state := (load("res://levels/map/map.tscn") as PackedScene).get_state()
	var found: Array[String] = []
	for i in state.get_node_count():
		found.append(String(state.get_node_path(i)))
	for path in ["./Summit/Enma", "./Summit/Mood", "./Summit/Lava/Moat", "./Summit/EnmaArena/Barrier"]:
		assert_has(found, path)


func test_the_camera_films_his_death_and_gives_the_view_back(lies: bool = use_parameters([false, true])) -> void:
	var cutscene: Cutscene = load("res://ui/cutscene/cutscene.tscn").instantiate()
	_root.add_child(cutscene)
	await _add_enma()
	if lies:
		_enma.play_anim(&"belly_flop", 0.0)
		_enma.anim_player.seek(2.2, true)
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0), "filmed")
	await wait_process_frames(3)
	assert_eq(_enma.anim_player.current_animation, &"belly_flop" if lies else &"death", "he gets up once more")
	assert_gt(_player.global_position.distance_to(_enma.global_position), 4.0, "the hero is out of the way")
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not is_instance_valid(_enma), 4.0), "ash while the game waits")
	assert_true(cutscene.is_playing())
	assert_false(_popup_shown())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 4.0), "ends")
	Engine.time_scale = 1.0
	assert_true(_ash() == null or not _ash()._heap.visible and not _ash()._crown.visible, "no ash or crown is left to walk through")
	assert_false(get_tree().paused and not Missions.has_popups())
	assert_true(Missions.is_processing())


func test_his_death_scene_cannot_be_skipped() -> void:
	var cutscene: Cutscene = load("res://ui/cutscene/cutscene.tscn").instantiate()
	_root.add_child(cutscene)
	await _add_enma()
	_kill()
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0), "filmed")
	await wait_process_frames(3)
	assert_false(cutscene._skip.visible, "no hint for what does not work")
	Input.action_press(&"ui_accept")
	assert_false(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 2.5), "plays on")
	Input.action_release(&"ui_accept")
	Engine.time_scale = FAST
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 5.0), "ends by itself")
	Engine.time_scale = 1.0
	assert_false(get_tree().paused and not Missions.has_popups())
