extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const SPOT := preload("res://systems/audio/spot_sound.gd")
const BAG_SCENE := preload("res://ui/inventory/inventory_screen.tscn")
const MOVES: Array[StringName] = [&"forward", &"back", &"run", &"block"]
const SLOTS: Array[StringName] = [&"equip_sound", &"eat_sound", &"grab_sound", &"jump_sound", &"land_dirt_sound", &"land_stone_sound", &"land_heavy_sound", &"step_dirt_sound", &"step_stone_sound", &"step_wood_sound", &"step_water_sound", &"step_grass_sound", &"step_sand_sound", &"step_forest_sound", &"step_dry_grass_sound", &"dodge_sound"]

var _player: Player
var _floor: StaticBody3D


class CountingStream extends AudioStream:
	var plays := 0
	static var generator := AudioStreamGenerator.new()
	var log: Array = []

	func _instantiate_playback() -> AudioStreamPlayback:
		plays += 1
		log.append(self)
		return generator.instantiate_playback()


func before_each() -> void:
	Inventory.load_state({})
	_floor = _box(Vector3(200, 1, 200), Vector3(0, -0.5, 0))
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 0)
	add_child_autofree(_player)
	await wait_physics_frames(20)


func after_each() -> void:
	for action in MOVES:
		Input.action_release(action)
	get_tree().paused = false
	Inventory.load_state({})


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)
	return body


func test_empty_slots_make_no_players_and_change_nothing() -> void:
	for slot in SLOTS:
		_player.set(slot, null)
	Inventory.add(&"sword", 1)
	_player.equip(&"sword")
	Input.action_press(&"forward")
	await wait_seconds(1.5)
	_player.state_machine.change_state(&"Jump")
	await wait_seconds(1.3)
	assert_true(_player.is_on_floor())
	assert_lt(_player.global_position.z, -3.0, "it walked")
	assert_true(_player._sfx.is_empty())


func test_equip_plays_once_paused_too_but_not_on_unequip_or_load() -> void:
	var sound := CountingStream.new()
	_player.equip_sound = sound
	Inventory.add(&"sword", 1)
	get_tree().paused = true
	_player.equip(&"sword")
	assert_eq(sound.plays, 1)
	assert_true(_player._sfx[&"equip"].can_process(), "plays in the paused bag")
	assert_eq(_player._sfx[&"equip"].bus, &"SFX")
	get_tree().paused = false
	_player.equip(&"sword")
	assert_false(_player.is_armed())
	assert_eq(sound.plays, 1, "putting it away is silent")
	_player.load_state({"equipped": ["sword"]})
	assert_true(_player.is_armed())
	assert_eq(sound.plays, 1, "a loaded save is silent")


func test_eating_plays_only_when_food_goes_down() -> void:
	var sound := CountingStream.new()
	_player.eat_sound = sound
	Inventory.add(&"rice_ball", 2)
	_player.equip(&"rice_ball")
	_player.eat_held()
	assert_eq(sound.plays, 0, "health is full")
	_player.stats.set_current(20.0, 50.0)
	_player.eat_held()
	assert_eq(sound.plays, 1)
	assert_eq(_player._sfx[&"eat"].bus, &"SFX")
	_player.eat_held()
	assert_eq(sound.plays, 1, "still chewing")


func test_picking_up_a_carry_item_plays_once() -> void:
	var sound := CountingStream.new()
	_player.grab_sound = sound
	var item := CarryItem.new()
	add_child_autofree(item)
	_player.pick_up(item)
	assert_eq(sound.plays, 1)
	_player.pick_up(item)
	assert_eq(sound.plays, 1, "hands already full")


func test_a_jump_plays_once_then_a_landing_once() -> void:
	var jump := CountingStream.new()
	var land := CountingStream.new()
	_player.jump_sound = jump
	_player.land_stone_sound = land
	assert_eq(land.plays, 0, "the drop into the scene is silent")
	_player.state_machine.change_state(&"Jump")
	assert_eq(jump.plays, 1)
	await wait_seconds(0.4)
	assert_false(_player.is_on_floor())
	assert_eq(land.plays, 0)
	await wait_seconds(1.0)
	assert_true(_player.is_on_floor())
	assert_eq([jump.plays, land.plays], [1, 1])
	assert_eq(_player._sfx[&"jump"].bus, &"SFX")
	assert_eq(_player._sfx[&"land"].bus, &"SFX")


func test_a_small_step_down_is_silent_and_a_real_drop_lands() -> void:
	var land := CountingStream.new()
	_player.land_stone_sound = land
	for drop: Array in [[0.25, 0], [1.5, 1]]:
		var ledge := _box(Vector3(2, 1, 2), Vector3(0, drop[0] - 0.5, 0))
		_player.global_position = Vector3(0, drop[0] + 5.0, 0)
		await wait_physics_frames(2)
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(0, drop[0] + 0.02, 0)
		await wait_physics_frames(10)
		assert_true(_player.is_on_floor())
		var before := land.plays
		Input.action_press(&"forward")
		await wait_seconds(1.4)
		Input.action_release(&"forward")
		assert_almost_eq(_player.global_position.y, 0.0, 0.1, "it walked off the ledge")
		assert_eq(land.plays - before, drop[1], "%.2f m down" % drop[0])
		ledge.free()


func test_a_teleport_never_lands() -> void:
	var land := CountingStream.new()
	_player.land_stone_sound = land
	_player.global_position = Vector3(0, 3.0, 5.0)
	await wait_seconds(1.2)
	assert_true(_player.is_on_floor())
	assert_eq(land.plays, 0)


func _steps(sound: CountingStream, actions: Array[StringName], seconds: float) -> Array:
	_player.stats.set_current(100.0, 9999.0)
	for action in actions:
		Input.action_press(action)
	await wait_seconds(0.4)
	var from := _player.global_position
	var before := sound.plays
	await wait_seconds(seconds)
	var walked := from.distance_to(_player.global_position)
	var count := sound.plays - before
	for action in actions:
		Input.action_release(action)
	await wait_seconds(0.4)
	return [walked, count]


func test_steps_follow_the_distance_walked_and_run() -> void:
	var stone := CountingStream.new()
	_player.step_stone_sound = stone
	await wait_seconds(1.0)
	assert_eq(stone.plays, 0, "standing is silent")
	var walk := await _steps(stone, [&"forward"], 3.0)
	assert_almost_eq(float(walk[1]), walk[0] / _player.walk_step_distance, 1.01, "walked %.1f m" % walk[0])
	_player.stats.set_current(100.0, 100.0)
	Settings.set_hold_run(true)
	var run := await _steps(stone, [&"back", &"run"], 2.5)
	Settings.set_hold_run(false)
	assert_gt(run[0], walk[0], "ran")
	assert_almost_eq(float(run[1]), run[0] / _player.run_step_distance, 1.01, "ran %.1f m" % run[0])
	assert_gt(run[1], 3)
	var before := stone.plays
	await wait_seconds(1.0)
	assert_eq(stone.plays, before, "standing again is silent")
	var audio := _player._sfx[&"step"]
	assert_eq(audio.bus, &"SFX")
	assert_between(audio.pitch_scale, 0.93, 1.07)


func test_no_steps_in_the_air() -> void:
	var stone := CountingStream.new()
	_player.step_stone_sound = stone
	Input.action_press(&"forward")
	await wait_seconds(0.5)
	_player.state_machine.change_state(&"Jump")
	await wait_physics_frames(2)
	var before := stone.plays
	var from := _player.global_position
	await wait_seconds(0.7)
	assert_false(_player.is_on_floor())
	assert_gt(from.distance_to(_player.global_position), 1.5)
	assert_eq(stone.plays, before)


func test_no_steps_against_a_wall() -> void:
	var stone := CountingStream.new()
	_player.step_stone_sound = stone
	_box(Vector3(6, 4, 1), Vector3(0, 2, -1.0))
	Input.action_press(&"forward")
	await wait_seconds(0.6)
	var before := stone.plays
	await wait_seconds(1.5)
	assert_eq(_player.state_machine.current_state.name, &"Walk")
	assert_eq(stone.plays, before)


func test_a_random_set_never_repeats_a_clip() -> void:
	var log: Array = []
	var set := AudioStreamRandomizer.new()
	for i in 3:
		var clip := CountingStream.new()
		clip.log = log
		set.add_stream(-1, clip)
	_player.step_stone_sound = set
	for i in 30:
		_player._play_step()
	assert_eq(log.size(), 30)
	for i in range(1, log.size()):
		assert_ne(log[i], log[i - 1])


func test_every_terrain_texture_has_its_ground() -> void:
	var assets: Object = load("res://levels/map/terrain_assets.tres")
	var names := range(assets.get_texture_count()).map(func(id: int) -> String: return assets.get_texture_asset(id).get(&"name"))
	assert_eq(names, ["grass", "stone", "dirt", "forest_floor", "cave_stone", "dry_grass", "cliff", "sand"])
	assert_eq(Player.TEXTURE_GROUNDS, [&"grass", &"stone", &"dirt", &"forest", &"stone", &"dry_grass", &"stone", &"sand"] as Array[StringName])


func test_a_kept_drop_plays_the_item_sound() -> void:
	var hud := HUD_SCENE.instantiate()
	add_child_autofree(hud)
	hud.item_sound = null
	hud.show_reward(5, &"rice_ball", true)
	assert_null(hud._item_audio.stream, "empty is silent")
	var sound := CountingStream.new()
	hud.item_sound = sound
	hud.show_reward(5, &"", false)
	hud.show_reward(5, &"rice_ball", false)
	assert_eq(sound.plays, 0, "coins only, or the bag was full")
	hud.show_reward(5, &"rice_ball", true)
	assert_eq(sound.plays, 1)
	assert_eq(hud._item_audio.bus, &"SFX")
	assert_eq(hud.reward_texts().size(), 3)


func test_opening_the_bag_plays_once() -> void:
	var bag := BAG_SCENE.instantiate()
	add_child_autofree(bag)
	bag.open_sound = null
	bag.close_sound = null
	bag.open()
	assert_false(bag._open_audio.playing, "empty is silent")
	bag.close()
	var sound := CountingStream.new()
	bag.open_sound = sound
	bag.open()
	assert_true(get_tree().paused)
	assert_true(bag._open_audio.can_process())
	assert_eq(bag._open_audio.bus, &"SFX")
	bag.open()
	bag.close()
	assert_eq(sound.plays, 1)


func test_every_slot_has_a_sound() -> void:
	for slot in SLOTS:
		assert_not_null(_player.get(slot), slot)
	for steps: AudioStreamRandomizer in [_player.step_dirt_sound, _player.step_stone_sound, _player.step_wood_sound, _player.step_water_sound, _player.step_grass_sound, _player.step_sand_sound, _player.step_forest_sound, _player.step_dry_grass_sound]:
		assert_gt(steps.streams_count, 4)
		assert_eq(steps.playback_mode, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)
		for i in steps.streams_count:
			assert_not_null(steps.get_stream(i))
	var fire: ArenaBarrier = autofree(load("res://systems/combat/fire_barrier.tscn").instantiate())
	assert_not_null(fire.rise_sound)
	assert_not_null(fire.lower_sound)
	assert_eq((fire.loop_sound as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD)
	for path in ["res://assets/sfx/world/ocean.ogg", "res://assets/sfx/world/cave_air.ogg"]:
		assert_true((load(path) as AudioStreamOggVorbis).loop, path)


func test_a_wooden_floor_has_its_own_step() -> void:
	assert_eq(_player._floor_sound(), _player.step_stone_sound)
	_floor.add_to_group(&"wood_floor")
	assert_eq(_player._floor_sound(), _player.step_wood_sound)
	var level := GDScript.new()
	level.source_code = "extends Node3D\nfunc is_wet(at: Vector3) -> bool:\n\treturn at.y < global_position.y\n"
	level.reload()
	var sea: Node3D = add_child_autofree(Node3D.new())
	sea.name = &"Sea"
	var near := Node3D.new()
	near.name = &"Near"
	near.set_script(level)
	sea.add_child(near)
	sea.position.y = -0.2
	assert_eq(_player._floor_sound(), _player.step_wood_sound)
	sea.position.y = 0.2
	assert_eq(_player._floor_sound(), _player.step_water_sound)


func test_far_sounds_are_not_made_and_far_loops_stop() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var place: Node3D = add_child_autofree(Node3D.new())
	var sound: AudioStream = load("res://assets/sfx/spirit/lock.wav")
	SPOT.play_at(place, sound, Vector3(0, 0, 50), 45.0)
	assert_eq(place.get_child_count(), 0)
	SPOT.play_at(place, sound, Vector3(0, 0, 5), 45.0)
	assert_eq(place.get_child_count(), 1)
	assert_eq(place.get_child(0).bus, &"SFX")
	await wait_seconds(1.5)
	assert_eq(place.get_child_count(), 0, "it frees itself")
	var brazier: Node3D = load("res://assets/summit/brazier.tscn").instantiate()
	brazier.position = Vector3(0, 0, 100)
	add_child_autofree(brazier)
	var crackle: AudioStreamPlayer3D = brazier.get_node(^"Crackle")
	assert_eq((crackle.stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD)
	await wait_seconds(0.8)
	assert_false(crackle.playing)
	brazier.position = Vector3(0, 0, 5)
	await wait_seconds(0.8)
	assert_true(crackle.playing)
	brazier.position = Vector3(0, 0, 100)
	await wait_seconds(0.8)
	assert_false(crackle.playing)
