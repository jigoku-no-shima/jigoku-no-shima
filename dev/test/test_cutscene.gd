extends GutTest

const CUTSCENE_SCENE := preload("res://ui/cutscene/cutscene.tscn")
const PAUSE_SCENE := preload("res://menu/pause_menu.tscn")
const GAME_SCENE := preload("res://game.tscn")
const THORN_WALL := preload("res://levels/map/thorn_wall.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const SPEED := 4.0

var _holder: Node3D
var _game: Node
var _missions: Dictionary
var _effects := 0


class InputProbe extends Node:
	var seen := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_pressed():
			seen += 1


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()


func before_each() -> void:
	Engine.time_scale = SPEED
	_effects = 0
	_holder = Node3D.new()
	add_child(_holder)


func after_each() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(_game):
		_game.free()
	if is_instance_valid(_holder):
		_holder.free()
	Dialogue.hide_dialogue()
	get_tree().paused = false
	Missions.load_state({"active": []})


func after_all() -> void:
	Missions.load_state(_missions)


func _effect() -> float:
	_effects += 1
	return 0.3


func _eye(at: Vector3) -> Camera3D:
	var eye := Camera3D.new()
	_holder.add_child(eye)
	eye.global_position = at
	eye.current = true
	return eye


func _cutscene() -> Cutscene:
	var cutscene := CUTSCENE_SCENE.instantiate() as Cutscene
	_holder.add_child(cutscene)
	return cutscene


func _shot(at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, at)


func _action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	get_viewport().push_input(press)
	var release := press.duplicate() as InputEventAction
	release.pressed = false
	get_viewport().push_input(release)


func _thorn_wall() -> Node3D:
	var wall := Node3D.new()
	wall.set_script(THORN_WALL)
	wall.set("removed_by_mission", &"sticky_situation")
	var clump := StaticBody3D.new()
	clump.name = "Thorn1"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	clump.add_child(shape)
	wall.add_child(clump)
	var shot := Marker3D.new()
	shot.name = "Shot"
	shot.position = Vector3(10.0, 2.0, 0.0)
	wall.add_child(shot)
	return wall


func _start_cedar_fight() -> void:
	Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": 1}})


func test_waits_for_dialogue_then_hands_the_camera_back() -> void:
	var eye := _eye(Vector3(0.0, 2.0, 6.0))
	var ui := CanvasLayer.new()
	_holder.add_child(ui)
	var cutscene := _cutscene()
	Dialogue.show_dialogue("Hello", ["OK"])
	cutscene.play(_shot(Vector3(20.0, 3.0, 0.0)), _effect)
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 0.6)
	assert_false(cutscene.is_playing(), "waits while a dialogue is open")
	Dialogue.hide_dialogue()
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0), "starts once the dialogue closes")
	assert_true(get_tree().paused, "game paused")
	assert_false(ui.visible, "other screens hidden")
	assert_true((cutscene.get_node("Camera") as Camera3D).current, "cutscene camera takes over")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0), "finishes")
	assert_eq(_effects, 1, "effect played once")
	assert_true(eye.current, "player camera is current again")
	assert_true(ui.visible, "screens shown again")
	assert_false(get_tree().paused, "game runs again")
	assert_eq(eye.global_position, Vector3(0.0, 2.0, 6.0), "player camera left where it was")


func test_leaving_in_the_middle_brings_the_popups_back() -> void:
	_eye(Vector3(0.0, 2.0, 6.0))
	var cutscene := _cutscene()
	cutscene.play(_shot(Vector3(20.0, 3.0, 0.0)), _effect)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	assert_false(Dialogue.visible, "hidden during the scene")
	_holder.free()
	assert_true(Dialogue.visible, "back after leaving")


func test_swallows_input_and_keeps_the_pause_menu_shut() -> void:
	_eye(Vector3(0.0, 2.0, 6.0))
	var menu := PAUSE_SCENE.instantiate() as CanvasLayer
	_holder.add_child(menu)
	var probe := InputProbe.new()
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	_holder.add_child(probe)
	var cutscene := _cutscene()
	cutscene.play(_shot(Vector3(20.0, 3.0, 0.0)), _effect)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	for action: StringName in [&"pause", &"inventory", &"missions", &"jump", &"attack"]:
		_action(action)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	get_viewport().push_input(key)
	assert_eq(probe.seen, 0, "no press reaches the game")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	_action(&"pause")
	assert_true(menu.visible, "pause works again afterwards")
	menu.close()
	assert_false(get_tree().paused)


func test_losing_focus_during_a_film_pauses_after_it(back: bool = use_parameters([false, true])) -> void:
	_eye(Vector3.ZERO)
	var cutscene := _cutscene()
	var menu := PAUSE_SCENE.instantiate()
	_holder.add_child(menu)
	cutscene.play(_shot(Vector3(4.0, 2.0, 0.0)), _effect)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0))
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	if back:
		menu.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(menu.visible, "never over the film")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 10.0), "the film ends")
	assert_eq(await Fixtures.wait_for(get_tree(), func() -> bool: return menu.visible, 0.5), not back)
	assert_eq(get_tree().paused, not back)


func test_without_a_camera_it_still_plays_the_effect() -> void:
	var cutscene := _cutscene()
	cutscene.play(_shot(Vector3(20.0, 3.0, 0.0)), _effect)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _effects == 1 and not cutscene.is_playing(), 10.0))
	assert_false(get_tree().paused)


func test_beating_cedar_breaks_the_wall_in_one_cutscene() -> void:
	_eye(Vector3(0.0, 2.0, 6.0))
	var cutscene := _cutscene()
	_start_cedar_fight()
	var wall := _thorn_wall()
	_holder.add_child(wall)
	await wait_physics_frames(2)
	Missions.defeated(&"cedar")
	Missions.changed.emit()
	Missions.changed.emit()
	assert_true(Missions.is_done(&"sticky_situation"))
	assert_eq(cutscene._queue.size(), 1, "one cutscene however often missions change")
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	var clump := wall.get_node("Thorn1") as StaticBody3D
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return clump.collision_layer == 0, 6.0), "collision goes while the scene still plays")
	var gone: WeakRef = weakref(wall)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gone.get_ref() == null, 20.0), "wall gone")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	Missions.changed.emit()
	assert_false(cutscene.is_waiting(), "no second cutscene")


func test_wall_finished_in_a_loaded_save_vanishes_without_a_cutscene() -> void:
	var cutscene := _cutscene()
	_start_cedar_fight()
	var wall := _thorn_wall()
	_holder.add_child(wall)
	Missions.load_state({"done": ["sticky_situation"]})
	await wait_physics_frames(3)
	assert_false(is_instance_valid(wall), "wall gone at once")
	assert_false(cutscene.is_waiting() or cutscene.is_playing(), "no cutscene on load")


func test_wall_already_cleared_at_start_vanishes_without_a_cutscene() -> void:
	var cutscene := _cutscene()
	Missions.load_state({"done": ["sticky_situation"]})
	var wall := _thorn_wall()
	_holder.add_child(wall)
	await wait_physics_frames(2)
	assert_false(is_instance_valid(wall))
	assert_false(cutscene.is_waiting() or cutscene.is_playing())


func test_wall_ignores_the_last_game_missions_before_a_load() -> void:
	var cutscene := _cutscene()
	Missions.load_state({"done": ["sticky_situation"]})
	var wall := _thorn_wall()
	_holder.add_child(wall)
	_start_cedar_fight()
	await wait_physics_frames(3)
	assert_true(is_instance_valid(wall), "wall stays for a slot without Cedar beaten")
	assert_false(cutscene.is_waiting() or cutscene.is_playing())


func _close_popups() -> bool:
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	return false


func test_finishing_splinter_breaks_the_map_wall() -> void:
	_game = GAME_SCENE.instantiate()
	add_child(_game)
	await wait_physics_frames(3)
	Missions.load_state({"active": ["splinter"], "steps": {"splinter": 0}})
	var cutscene := _game.get_node("Cutscene") as Cutscene
	Missions.talked_to(&"tetsu")
	await wait_physics_frames(2)
	assert_true(Missions.is_done(&"splinter"))
	assert_true(_game.has_node("Map/Forest/ThornWall"), "wall waits for the cutscene")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _close_popups() or cutscene.is_playing(), 8.0), "cutscene starts once the popups close")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _game.has_node("Map/Forest/ThornWall"), 20.0), "wall breaks")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0), "cutscene ends")
	assert_false(get_tree().paused)


func test_beating_mezu_burns_the_seal_in_a_cutscene() -> void:
	_game = GAME_SCENE.instantiate()
	add_child(_game)
	await wait_physics_frames(3)
	var cutscene := _game.get_node("Cutscene") as Cutscene
	var seal := _game.get_node("Map/Pass/CaveMouth/Seal")
	var player := _game.get_node("Map/Player") as Player
	var mezu := _game.get_node("Map/Pass/Mezu") as ArenaBoss
	mezu.stats.take_damage(1000000.0)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(seal), "seal stays after the kill lands")
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0), "cutscene starts")
	assert_true(is_instance_valid(seal), "seal still there when the cutscene starts")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _game.has_node("Map/Pass/CaveMouth/Seal"), 15.0), "seal burns away")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0), "cutscene ends")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _game.has_node("Map/Pass/CaveMouth/Unseal"), 3.0), "its effect node is gone too")
	assert_true(player.camera.current, "player camera back")
	assert_false(get_tree().paused)
	assert_false(cutscene.is_waiting(), "plays once")


func test_loading_a_beaten_mezu_leaves_no_seal_and_no_cutscene() -> void:
	_game = GAME_SCENE.instantiate()
	add_child(_game)
	await wait_physics_frames(3)
	var cutscene := _game.get_node("Cutscene") as Cutscene
	(_game.get_node("WorldState")).load_state({"beaten": ["Map/Pass/Mezu"]})
	await wait_physics_frames(3)
	assert_false(_game.has_node("Map/Pass/Mezu"), "Mezu gone")
	assert_false(_game.has_node("Map/Pass/CaveMouth/Seal"), "seal gone")
	assert_false(_game.has_node("Map/Pass/CaveMouth/Unseal"), "effect node gone")
	await Fixtures.wait_for(get_tree(), func() -> bool: return false, 1.5)
	assert_false(cutscene.is_waiting() or cutscene.is_playing(), "no cutscene")


func test_camera_turns_smoothly_past_the_shot() -> void:
	var cutscene: Cutscene = CUTSCENE_SCENE.instantiate()
	_holder.add_child(cutscene)
	var shot := Transform3D(Basis.from_euler(Vector3(-0.3, 0.0, 0.0)), Vector3(0, 4, 0))
	for yaw: float in [-170.0, -90.0, 0.0, 60.0, 179.0]:
		var eye := Transform3D(Basis.from_euler(Vector3(-0.4, deg_to_rad(yaw), 0.0)), Vector3(0.5, 2, -9))
		var path := cutscene._path(eye, shot, 2.0, 2.0)
		var last := eye.basis.get_rotation_quaternion()
		for i in range(1, 91):
			cutscene._pose(i / 90.0, path, eye.basis.get_rotation_quaternion(), shot.basis.get_rotation_quaternion(), 0.0, 0.0)
			var now := cutscene._camera.global_basis
			assert_lt(rad_to_deg(last.angle_to(now.get_rotation_quaternion())), 5.0, "no flip from %d" % yaw)
			assert_almost_eq(now.x.y, 0.0, 0.001, "level")
			last = now.get_rotation_quaternion()
		assert_true(cutscene._camera.global_transform.is_equal_approx(shot))


func test_the_world_goes_on_and_only_the_fight_stands_still() -> void:
	_eye(Vector3(0.0, 2.0, 6.0))
	var leaves := GPUParticles3D.new()
	var sleeping := Node3D.new()
	sleeping.process_mode = Node.PROCESS_MODE_DISABLED
	var hidden_leaves := GPUParticles3D.new()
	sleeping.add_child(hidden_leaves)
	var villager: Node3D = load("res://characters/npcs/yohei.tscn").instantiate()
	var led: Node3D = load("res://characters/npcs/joen.tscn").instantiate()
	var foe: Node3D = load("res://characters/enemies/gaki/gaki.tscn").instantiate()
	var clock: Node = load("res://levels/map/day_night.tscn").instantiate()
	for node: Node in [leaves, sleeping, villager, led, foe, clock]:
		_holder.add_child(node)
	led.set("_escorting", true)
	var cutscene := _cutscene()
	await get_tree().process_frame
	cutscene.play(_shot(Vector3(0.0, 2.0, 4.0)), _effect)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0))
	await get_tree().process_frame
	assert_true(get_tree().paused, "clock, saves, damage and moments still wait")
	assert_true(leaves.can_process())
	assert_true(villager.can_process())
	assert_false(hidden_leaves.can_process(), "what slept sleeps on")
	assert_false(foe.can_process())
	assert_false(clock.can_process())
	assert_eq(led.can_process(), not led.is_escorting())
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 10.0))
	for node: Node in [leaves, villager, led, foe]:
		assert_eq(node.process_mode, Node.PROCESS_MODE_INHERIT, node.name)
	get_tree().paused = true
	assert_false(villager.can_process(), "a menu stops him as before")
	get_tree().paused = false


## The hero with another camera on, like the end of a talk
func _hero_with_other_view(talking: bool) -> Array[Node]:
	var player := PLAYER_SCENE.instantiate() as Player
	_holder.add_child(player)
	player.set_physics_process(false)
	player.is_talking = talking
	return [player, _eye(Vector3(3.0, 2.0, 6.0))]


func test_a_film_that_caught_a_talk_camera_gives_the_view_to_the_player() -> void:
	for kind: String in ["waits", "urgent", "now"]:
		var both := _hero_with_other_view(false)
		var cutscene := _cutscene()
		if kind == "now":
			cutscene.play_now(_effect, func() -> void: pass)
		else:
			cutscene.play(_shot(Vector3(20.0, 3.0, 0.0)), _effect, kind == "urgent")
		assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0), kind)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0), kind)
		assert_true((both[0] as Player).camera.current, "%s: his own camera" % kind)
		for node: Node in [cutscene, both[0], both[1]]:
			node.free()


func test_a_film_inside_a_talk_goes_back_to_the_talk() -> void:
	var both := _hero_with_other_view(true)
	var cutscene := _cutscene()
	cutscene.play_act(_shot(Vector3(20.0, 3.0, 0.0)), _effect, func() -> void: pass)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	assert_true((both[1] as Camera3D).current, "still the talk")


func test_a_talk_that_ends_during_its_film_leaves_the_player_his_view() -> void:
	var both := _hero_with_other_view(true)
	var player := both[0] as Player
	var cutscene := _cutscene()
	var ends := func() -> float:
		player.is_talking = false
		return 0.3
	cutscene.play_act(_shot(Vector3(20.0, 3.0, 0.0)), ends, func() -> void: pass)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 5.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 15.0))
	assert_true(player.camera.current)
