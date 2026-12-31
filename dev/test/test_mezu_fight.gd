extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const Tumble := preload("res://characters/enemies/boss/boss_tumble.gd")

var _player: Player
var _mezu: MezuBoss


func _start(at := Vector3(0, 0.05, 5)) -> void:
	Missions.load_state({"active": []})
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	_mezu = await _spawn(MEZU, Vector3.ZERO)


func _add_arena() -> Area3D:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = 13.65
	round_shape.height = 12.0
	shape.shape = round_shape
	arena.add_child(shape)
	_root.add_child(arena)
	return arena


func _until(what: Callable, seconds: float, why: String) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), what, seconds), why)


func _to_phase(phase: int) -> void:
	for health: float in [_mezu.phase_two_health, _mezu.phase_three_health].slice(0, phase - 1):
		_mezu.state_machine.change_state(&"Idle")
		_mezu.stats.current_health = health - 1.0
		_mezu.state_machine.change_state(&"Chase")
		await _until(func() -> bool: return _state(_mezu) == &"Shift", 4.0, "turns")
		await _until(func() -> bool: return _state(_mezu) != &"Shift", 6.0, "turned")
	assert_eq(_mezu.phase, phase)


func _assert_fresh() -> void:
	assert_eq(_state(_mezu), &"Idle")
	assert_eq(_mezu.phase, 1)
	assert_eq(_mezu.stats.current_health, _mezu.stats.get_stat(StatNames.MAX_HEALTH))
	assert_true(_mezu.look.whole, "the spear is whole again")
	assert_eq(_mezu.look.glow, 0.0)
	assert_eq(_mezu.max_combo, 1)
	assert_eq(_mezu.cut_off_attack, MEZU_THRUST)
	assert_false(_mezu.hurtbox.ignores_hits)
	assert_eq(_mezu.anim_player.current_animation, &"sharpen" if _mezu.arena != null else &"idle")
	assert_eq(_mezu.look._flying.size(), 0, "no chain in the air")


func test_every_phase_has_its_own_attacks_and_every_clip_exists() -> void:
	await _start()
	var clips := {}
	for number in [1, 2, 3]:
		_mezu.begin_phase(number)
		clips[number] = _mezu.attacks.map(func(attack: BossAttack) -> StringName: return attack.anim)
		for clip: StringName in clips[number]:
			assert_true(_mezu.has_anim(clip), clip)
	assert_does_not_have(clips[1], &"attackUpperpunch")
	assert_has(clips[2], &"attackUpperpunch")
	for clip: StringName in clips[3]:
		assert_does_not_have(clips[2], clip)
	for clip: StringName in [&"kneel", &"sharpen", &"wipe", &"edge", &"rise", &"brace", &"skid", &"leave", &"loom", &"veil", &"strain", &"burst", &"whirl", &"leap", &"idle3", &"walk3", &"run3", &"stun3", &"death3"]:
		assert_true(_mezu.has_anim(clip), clip)


func test_one_huge_blow_still_goes_through_both_changes() -> void:
	await _start()
	_mezu.stats.current_health = 5.0
	_mezu.state_machine.change_state(&"Chase")
	var turns: Array[int] = []
	_mezu.state_machine.state_changed.connect(func(from: State, to: State) -> void:
		if to.name == &"Shift" or from.name == &"Shift":
			turns.append(_mezu.phase))
	await _until(func() -> bool:
		get_tree().paused = false
		_player.stats.set_current(100.0, 100.0)
		return _mezu.phase == 3 and _state(_mezu) != &"Shift", 20.0, "in the last phase")
	assert_eq(turns, [2, 2, 2, 3] as Array[int])
	assert_false(_mezu.look.whole)


func test_cannot_be_hurt_while_he_changes(asleep_story: bool = use_parameters([false, true])) -> void:
	await _start()
	if asleep_story:
		_mezu.wakes_for = &"the_seal"
		Missions.load_state({"active": ["the_seal"], "steps": {"the_seal": 0}})
	_mezu.stats.current_health = _mezu.phase_two_health - 1.0
	_mezu.state_machine.change_state(&"Idle")
	_mezu.state_machine.change_state(&"Chase")
	await _until(func() -> bool: return _state(_mezu) == &"Shift", 4.0, "turns")
	await wait_physics_frames(3)
	assert_true(_mezu.hurtbox.ignores_hits)
	await _until(func() -> bool: return _state(_mezu) != &"Shift", 5.0, "turned")
	await wait_physics_frames(2)
	assert_false(_mezu.hurtbox.ignores_hits)


func test_reset_in_every_phase(phase: int = use_parameters([1, 2, 3])) -> void:
	await _start()
	await _to_phase(phase)
	_mezu.state_machine.change_state(&"Idle")
	_mezu.use_attack(_mezu.attacks[0])
	_mezu.state_machine.change_state([&"Attack", &"Fog", &"Whirl"][phase - 1])
	await wait_seconds(1.1)
	_mezu.global_position = Vector3(3, 0, 3)
	_mezu.reset_fight()
	_assert_fresh()
	assert_almost_eq(_mezu.global_position.distance_to(Vector3.ZERO), 0.0, 0.01)
	await wait_seconds(0.3)
	assert_false(_mezu.marker.is_showing(), "no mark left")
	assert_false(_mezu.ring.is_showing(), "no ring left")
	assert_false(_mezu.hitbox.monitoring)
	await wait_seconds(0.5)
	assert_eq(_mezu.fog.thickness, 0.0, "the fog lifts")


func test_reset_in_the_middle_of_the_break(at: float = use_parameters([0.5, 2.6])) -> void:
	await _start()
	await _to_phase(2)
	_mezu.stats.current_health = _mezu.phase_three_health - 1.0
	_mezu.state_machine.change_state(&"Idle")
	_mezu.state_machine.change_state(&"Shift")
	await wait_seconds(at)
	_mezu.reset_fight()
	_assert_fresh()
	await wait_seconds(1.0)
	assert_true(_mezu.look.whole, "nothing breaks it later")


func test_dying_in_the_fog_stops_him() -> void:
	await _start()
	await _to_phase(2)
	assert_eq(_state(_mezu), &"Fog", "charges right after the fog comes")
	_player.stats.take_damage(9999.0)
	await wait_physics_frames(3)
	assert_eq(_state(_mezu), &"Idle")
	assert_false(_mezu.hitbox.monitoring)
	await _until(func() -> bool: return _mezu.phase == 1, 6.0, "reset")
	_assert_fresh()


func test_leaving_during_the_fog_resets_him() -> void:
	await _start()
	_mezu.arena = _add_arena()
	_mezu.leave_grace = 0.3
	await _to_phase(2)
	_player.global_position = Vector3(50, 0.05, 0)
	await _until(func() -> bool: return _state(_mezu) == &"Idle", 1.5, "gives up")
	_assert_fresh()


func test_fog_charge_shows_its_lane_first_and_hits_only_there() -> void:
	await _start()
	_mezu.arena = _add_arena()
	await _to_phase(2)
	var state: State = _mezu.state_machine.current_state
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for round in 2:
		_player.stats.set_current(100.0, 100.0)
		await _until(func() -> bool: return state._step == 1, 5.0, "stands still first")
		assert_true(_mezu.marker.is_showing(), "lane on the ground")
		assert_gt(_mezu.horizontal_distance_to(_player.global_position), 5.5, "from far off")
		assert_true(state.threatens(_player.global_position, 0.0), "the lane runs through the player")
		var warned := 0.0
		while state._step == 1:
			await get_tree().physics_frame
			warned += 1.0 / 60.0
		assert_gt(warned, 0.8, "time to step out")
		if round == 0:
			_player.global_position += state._way.cross(Vector3.UP) * 1.6
			assert_false(state.threatens(_player.global_position, 0.2))
		await _until(func() -> bool: return state._step != 2, 4.0, "ran by")
		assert_eq(_player.stats.current_health < 100.0, round == 1, "round %d" % round)


func test_whirl_hits_everywhere_inside_its_mark(case: Array = use_parameters([[0.8, true], [3.2, true], [5.2, false]])) -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.stats.set_current(100.0, 100.0)
	_player.global_position = _mezu.global_position + Vector3(0, 0.02, case[0])
	_mezu.state_machine.change_state(&"Whirl")
	assert_true(_mezu.ring.is_showing())
	await wait_seconds(1.4)
	assert_eq(_player.stats.current_health, 100.0, "warned")
	assert_eq(_state(_mezu), &"Whirl")
	await wait_seconds(1.2)
	assert_eq(_player.stats.current_health < 100.0, case[1], "at %.1f m" % case[0])


func test_the_whirling_chains_stay_inside_the_mark() -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = _mezu.global_position + Vector3(0, 0.02, 5.2)
	_mezu.state_machine.change_state(&"Whirl")
	var far := 0.0
	while _state(_mezu) == &"Whirl":
		await get_tree().process_frame
		for chain: Node3D in _mezu.look._chains.values():
			var away: Vector3 = (chain._end.global_position - _mezu.global_position) * Vector3(1.0, 0.0, 1.0)
			far = maxf(far, away.length() + 0.1)
	gut.p("chain reaches %.2f m" % far)
	assert_between(far, _mezu.whirl_outer - 0.4, _mezu.whirl_outer + 0.03)


func test_after_the_whirl_he_stands_open() -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = _mezu.global_position + Vector3(0, 0.02, 1.4)
	_mezu.state_machine.change_state(&"Whirl")
	await wait_seconds(2.95)
	_player.stats.set_current(100.0, 100.0)
	assert_false(_mezu.ring.is_showing(), "the mark is gone")
	assert_false(_mezu.hurtbox.ignores_hits)
	await wait_seconds(1.2)
	assert_eq(_state(_mezu), &"Whirl", "still finding his feet")
	assert_eq(_player.stats.current_health, 100.0)


func test_leap_lands_on_its_mark() -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for moved in [0.0, 2.6]:
		_mezu.state_machine.change_state(&"Idle")
		_mezu.global_position = Vector3.ZERO
		_player.global_position = Vector3(0, 0.02, 6)
		await wait_physics_frames(4)
		_player.stats.set_current(100.0, 100.0)
		_mezu.state_machine.change_state(&"Leap")
		await wait_seconds(0.45)
		_player.global_position.x += moved
		await wait_seconds(0.75)
		assert_eq(_player.stats.current_health < 100.0, moved == 0.0, "moved %.1f" % moved)
		assert_almost_eq(_mezu.global_position.z, 4.5, 0.6)
		_player.velocity = Vector3.ZERO


func test_killing_him_in_the_last_phase_ends_it() -> void:
	await _start()
	await _to_phase(3)
	watch_signals(_mezu)
	_mezu.stats.take_damage(9999.0)
	assert_eq(_state(_mezu), &"Dead")
	assert_eq(_mezu.anim_player.current_animation, &"death3")
	assert_signal_emitted(_mezu, "beaten")
	var mezu: WeakRef = weakref(_mezu)
	_mezu = null
	await _until(func() -> bool:
		get_tree().paused = false
		return mezu.get_ref() == null, 6.0, "gone")


func test_walks_his_post_again_after_a_fight() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.free()
	_mezu = MEZU.instantiate()
	_mezu.arena = _add_arena()
	_mezu.wakes_for = &"the_seal"
	Missions.load_state({"active": []})
	_root.add_child(_mezu)
	await wait_physics_frames(5)
	assert_eq(_mezu.anim_player.current_animation, &"sharpen")
	assert_true(_mezu.look._stone != null)
	_mezu.state_machine.current_state.finish_up()
	await wait_seconds(1.5)
	assert_eq(_mezu.anim_player.current_animation, &"walk")
	assert_gt(_mezu.global_position.length(), 0.6, "on his way")
	_mezu.reset_fight()
	assert_true(_mezu.has_post())
	_mezu.meet()
	_mezu.state_machine.change_state(&"Chase")
	_mezu.reset_fight()
	assert_eq(_mezu.anim_player.current_animation, &"sharpen", "back at work after a fight")
	_mezu.reset_fight()
	assert_eq(_mezu.anim_player.current_animation, &"sharpen", "also when he was already waiting")


func test_keeps_his_post_at_the_spots_of_the_map_and_fights_from_his_place() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.free()
	_mezu = MEZU.instantiate()
	_mezu.arena = _add_arena()
	for at: Vector3 in [Vector3(-5, 0, 3), Vector3(-5, 0, 5)]:
		var spot := Marker3D.new()
		spot.position = at
		_root.add_child(spot)
		_mezu.post.append(spot)
	_root.add_child(_mezu)
	await wait_physics_frames(5)
	assert_almost_eq(_mezu.global_position.distance_to(Vector3(-5, 0, 3)), 0.0, 0.1)
	_mezu.state_machine.current_state.finish_up()
	await _until(func() -> bool: return _mezu.global_position.z > 4.5, 4.0, "walks to the second spot")
	await _until(func() -> bool: return _mezu.anim_player.current_animation == &"idle", 4.0, "looks out from there")
	await _until(func() -> bool: return _mezu.anim_player.current_animation == &"sharpen", 14.0, "comes back, kneels and sharpens")
	assert_almost_eq(_mezu.global_position.distance_to(Vector3(-5, 0, 3)), 0.0, 0.5, "at the first spot")
	assert_almost_eq(_mezu.arena_center().length(), 0.0, 0.01)
	_mezu.meet()
	_mezu.global_position = Vector3(4, 0, -4)
	_mezu.reset_fight()
	assert_almost_eq(_mezu.global_position.distance_to(Vector3(-5, 0, 3)), 0.0, 0.01, "back on his post after a fight")
	assert_eq(_mezu.anim_player.current_animation, &"sharpen")


class Unseen:
	extends ArenaBarrier
	var shown := false

	func is_intro_over() -> bool:
		return shown


func test_before_his_scene_he_notices_a_player_still_outside_the_ring() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.arena = _add_arena()
	_mezu.global_position = Vector3(0, 0, 8)
	_player.global_position = Vector3(0, 0.05, 17.5)
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(2)
	assert_false(_mezu.player_in_arena(), "without a scene only the ring counts")
	var barrier := Unseen.new()
	_mezu.barrier = barrier
	assert_true(_mezu.player_in_arena())
	_player.global_position = Vector3(0, 0.05, 20.0)
	assert_false(_mezu.player_in_arena(), "too far")
	_player.global_position = Vector3(0, 0.05, 17.5)
	barrier.shown = true
	assert_false(_mezu.player_in_arena(), "later only the ring counts")
	_mezu.barrier = null
	barrier.free()


func test_his_post_on_the_map_is_inside_the_ring() -> void:
	var map: Node = (load("res://levels/map/map.tscn") as PackedScene).instantiate()
	var middle: Vector3 = (map.get_node(^"Pass/MezuArena/Shape") as Node3D).position
	var spots := map.get_node(^"Pass/MezuArena/Post").get_children()
	assert_eq(spots.size(), 2)
	for spot: Marker3D in spots:
		assert_lt(Vector2(spot.position.x - middle.x, spot.position.z - middle.z).length(), 12.0, spot.name)
	map.free()


func test_nothing_new_is_saved() -> void:
	await _start()
	assert_false(_mezu.has_method(&"save_state"))


func test_still_answers_circles_with_the_broken_spear() -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.begin_phase(3)
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for case: Array in [[2.4, &"slash"], [4.0, &"lash"]]:
		_player.global_position = Vector3(0, 0.05, -case[0])
		_mezu._circled_for = 2.0
		_mezu._swings_left = 0
		assert_true(_mezu.wants_cut_off())
		assert_eq(_mezu.start_cut_off(), &"Attack")
		assert_eq(_mezu.current_attack.anim, case[1])
		assert_true(_mezu.aims_ahead)


class Waiting:
	extends ArenaBarrier
	var shown := false

	func is_intro_over() -> bool:
		return shown


func test_waits_at_his_work_until_his_scene_starts() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.free()
	_mezu = MEZU.instantiate()
	_mezu.arena = _add_arena()
	_root.add_child(_mezu)
	var barrier := Waiting.new()
	_mezu.barrier = barrier
	_player.global_position = Vector3(0, 0.05, 6)
	await wait_physics_frames(20)
	assert_eq(_state(_mezu), &"Idle", "does not walk off before the scene")
	assert_eq(_mezu.anim_player.current_animation, &"sharpen")
	barrier._intro_waiting = true
	await wait_physics_frames(5)
	assert_eq(_mezu.anim_player.process_mode, Node.PROCESS_MODE_ALWAYS, "goes on while the camera flies to him")
	barrier._intro_waiting = false
	await wait_physics_frames(5)
	assert_eq(_mezu.anim_player.process_mode, Node.PROCESS_MODE_INHERIT, "called off")
	assert_eq(_mezu.anim_player.current_animation, &"sharpen")
	barrier.shown = true
	await _until(func() -> bool: return _state(_mezu) != &"Idle", 2.0, "fights after it")
	_mezu.barrier = null
	barrier.free()


func test_legs_stand_still_when_he_does() -> void:
	await _start(Vector3(0, 0.05, 30))
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_mezu.play_anim(&"run")
	await wait_seconds(0.4)
	assert_eq(_mezu.anim_player.current_animation, &"idle", "blocked, so he stands")
	for i in 20:
		_mezu.global_position.x += 0.1
		await get_tree().physics_frame
	assert_eq(_mezu.anim_player.current_animation, &"run", "runs on")


func test_charge_starts_with_a_coil_and_ends_in_a_skid() -> void:
	await _start(Vector3(0, 0.05, -6))
	_mezu.state_machine.change_state(&"Idle")
	_mezu.state_machine.change_state(&"Charge")
	var clips: Array[StringName] = []
	await _until(func() -> bool:
		var now := StringName(_mezu.anim_player.current_animation)
		if now != &"" and (clips.is_empty() or clips[-1] != now):
			clips.append(now)
		return _state(_mezu) != &"Charge", 5.0, "done")
	assert_eq(clips.slice(0, 3), [&"brace", &"attackRun", &"skid"] as Array[StringName])


func test_his_chains_hang_beside_him_and_never_whip(state: StringName = use_parameters([&"Whirl", &"Attack"])) -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = _mezu.global_position + Vector3(0, 0.02, 4.4)
	if state == &"Attack":
		_mezu.use_attack(_mezu.broken_attacks[2])
	_mezu.state_machine.change_state(state)
	var deepest := 0.0
	var fastest := 0.0
	var last := {}
	var left := 5.0
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		for bone: StringName in _mezu.look._chains:
			var chain: Node3D = _mezu.look._chains[bone]
			if _mezu.look._flying.has(bone) or not chain._end.visible:
				last.erase(bone)
				continue
			for i in range(3, chain._knots.size()):
				var knot: Vector3 = chain._knots[i]
				var near: PackedInt32Array = _mezu.look._solids.near(knot, 0.1, PackedInt32Array())
				deepest = maxf(deepest, knot.distance_to(_mezu.look._solids.out_of(knot, near, 1.0)))
			if not last.has(bone):
				last[bone] = [left, chain._knots[-1]]
			elif last[bone][0] - left > 0.05:
				fastest = maxf(fastest, chain._knots[-1].distance_to(last[bone][1]) / (last[bone][0] - left))
				last[bone] = [left, chain._knots[-1]]
	gut.p("deepest %.3f m, fastest %.1f m/s" % [deepest, fastest])
	assert_lt(deepest, 0.05, "outside his body and his weapons")
	assert_lt(fastest, 18.0, "no whip")


func test_he_puts_the_stone_away_and_stands_before_he_fades() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_mezu.play_anim(&"sharpen")
	await wait_seconds(0.3)
	assert_true(_mezu.look._stone.visible)
	_mezu.play_anim(&"leave", 0.2)
	await wait_seconds(1.0)
	assert_true(_mezu.look._stone.visible, "still in his hand while he looks up")
	await wait_seconds(1.7)
	assert_false(_mezu.look._stone.visible, "in his sash")
	assert_lt(_mezu.anim_player.get_animation(&"leave").length, _mezu.LEAVE + _mezu.LOST_AT - _mezu.LOOK_AT - 0.35, "he stands before he fades")


func test_his_steps_leave_prints_that_go_away() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_mezu.play_anim(&"walk")
	for i in 240:
		_mezu.global_position.z += 2.07 / 60.0
		await get_tree().physics_frame
	var prints := _root.get_children().filter(func(node: Node) -> bool: return node is Decal)
	assert_between(prints.size(), 6, 9, "one for each step")
	_mezu.free()
	assert_true(is_instance_valid(prints[0]), "they stay when he is gone")


func test_his_chains_never_go_through_the_hero(state: StringName = use_parameters([&"Whirl", &"Attack"])) -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.look.snap()
	_mezu.begin_phase(3)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = _mezu.global_position + Vector3(0, 0.02, -2.2)
	_player.hurtbox.ignores_hits = true
	_mezu.rotation.y = 0.0
	if state == &"Attack":
		_mezu.use_attack(_mezu.broken_attacks[2])
	_mezu.state_machine.change_state(state)
	var deepest := 0.0
	var held := 0
	var behind := 0
	var left := 3.4
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		held = maxi(held, _mezu.look._held.size())
		var feet := _player.global_position
		var ahead := (feet - _mezu.global_position) * Vector3(1.0, 0.0, 1.0)
		for chain: Node3D in _mezu.look._chains.values():
			if not chain._end.visible:
				continue
			for knot: Vector3 in chain._knots:
				var off := (knot - feet) * Vector3(1.0, 0.0, 1.0)
				if off.dot(ahead) > 0.0 and off.slide(ahead.normalized()).length() < 0.2:
					behind += 1
				var axis := Geometry3D.get_closest_point_to_segment(knot, feet, feet + Vector3.UP * 1.8)
				deepest = maxf(deepest, 0.3 - knot.distance_to(axis))
	gut.p("held %d, behind %d, deepest %.3f m" % [held, behind, deepest])
	assert_eq(held, 2 if state == &"Whirl" else 1, "each chain reaches him")
	assert_eq(behind, 0, "nothing of them behind him")
	assert_lt(deepest, 0.06, "never through him")


func test_the_first_whirl_comes_soon_after_the_break_but_not_at_once() -> void:
	await _start()
	_mezu.state_machine.change_state(&"Idle")
	_mezu.begin_phase(2)
	_mezu.state_machine.change_state(&"Shift")
	_mezu.state_machine.change_state(&"Chase")
	assert_eq(_mezu.next_special(), &"Fog", "still in the second phase")
	_mezu.begin_phase(3)
	_mezu._whirl_wait = 2.5
	_mezu.state_machine.change_state(&"Shift")
	_mezu.state_machine.change_state(&"Chase")
	assert_between(_mezu._whirl_wait, 0.01, 0.2)


func test_the_spear_breaks_in_a_scene_of_its_own() -> void:
	await _start()
	var cutscene: Cutscene = preload("res://ui/cutscene/cutscene.tscn").instantiate()
	_root.add_child(cutscene)
	await _to_phase(2)
	_mezu.state_machine.change_state(&"Idle")
	_mezu.stats.current_health = _mezu.phase_three_health - 1.0
	_mezu.state_machine.change_state(&"Chase")
	await _until(cutscene.is_playing, 4.0, "filmed")
	assert_true(get_tree().paused)
	assert_true(_mezu.look.whole)
	await _until(func() -> bool: return not _mezu.look.whole, 4.0, "breaks while the game waits")
	assert_true(cutscene.is_playing())
	await _until(func() -> bool: return _state(_mezu) != &"Shift", 6.0, "goes on")
	assert_false(get_tree().paused)
	assert_eq(_mezu.phase, 3)
	assert_false(_mezu.in_scene)
	assert_false(_mezu.hurtbox.ignores_hits)
	assert_eq(_mezu.anim_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(_mezu.state_machine.process_mode, Node.PROCESS_MODE_INHERIT)


func test_gets_up_before_a_second_fight() -> void:
	await _start(Vector3(0, 0.05, 40))
	_mezu.free()
	_mezu = MEZU.instantiate()
	_mezu.arena = _add_arena()
	_root.add_child(_mezu)
	await wait_physics_frames(5)
	assert_eq(_mezu.anim_player.current_animation, &"sharpen")
	_player.global_position = _mezu.global_position + Vector3(0, 0.05, 6)
	await _until(func() -> bool: return _mezu.anim_player.current_animation == &"leave", 2.0, "puts the stone away")
	assert_eq(_state(_mezu), &"Idle")
	await _until(func() -> bool: return _state(_mezu) == &"Alert", 2.5, "stands and comes")
	assert_false(_mezu.look._stone.visible)


func test_kneeling_he_is_solid_to_the_knees_and_only_before_the_fight() -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 40)
	_root.add_child(_player)
	_mezu = MEZU.instantiate()
	_mezu.arena = _add_arena()
	_mezu.wakes_for = &"the_seal"
	_root.add_child(_mezu)
	await wait_physics_frames(5)
	_player.global_position = Vector3(0, 0.05, 4)
	await wait_physics_frames(5)
	assert_eq(_mezu._kneel.collision_layer, 1)
	var skip: Array[RID] = [_mezu.get_rid(), _player.get_rid()]
	var knee := _mezu.look.hand_place(&"mixamorig_LeftLeg")
	var query := PhysicsPointQueryParameters3D.new()
	query.exclude = skip
	query.position = Vector3(knee.x, 0.6, knee.z)
	assert_false(_mezu.get_world_3d().direct_space_state.intersect_point(query).is_empty(), "the knee is solid")
	_mezu.meet()
	await wait_physics_frames(2)
	assert_eq(_mezu._kneel.collision_layer, 0)


func test_ramming_the_hero_does_not_stop_him(state: StringName = use_parameters([&"Charge", &"Fog"])) -> void:
	await _start()
	_mezu.arena = _add_arena()
	await _to_phase(2)
	_player.global_position = Vector3(0, 0.05, -6.5)
	_mezu.global_position = Vector3.ZERO
	_mezu.rotation.y = 0.0
	_mezu.state_machine.change_state(state)
	await _until(func() -> bool: return _player.state_machine.current_state.name == &"Hurt", 8.0, "hit")
	var hit_at := _mezu.global_position
	var way := -_mezu.global_basis.z
	var health := _player.stats.current_health
	assert_true(_mezu in _player.get_collision_exceptions(), "through him")
	await _until(func() -> bool: return _mezu.anim_player.current_animation == &"skid", 2.0, "the skid he has")
	assert_gt((_mezu.global_position - hit_at).dot(way), 1.0, "he runs on")
	await _until(func() -> bool: return _player.state_machine.current_state.name != &"Hurt", 3.0, "gets up")
	var lying := 0
	for frame in 12:
		await get_tree().process_frame
		for node in _player.get_children():
			lying += 1 if node.get_script() == Tumble and node._fall.influence > 0.0 else 0
	assert_eq(lying, 0, "he stays up")
	assert_eq(_player.stats.current_health, health, "one hit")
	await _until(func() -> bool: return _player.get_collision_exceptions().is_empty(), 1.0, "solid again")
