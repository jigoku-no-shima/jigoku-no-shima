extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER := preload("res://characters/player/character_1.tscn")
const ENMA := preload("res://characters/enemies/enma/enma.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const SAMISHI := preload("res://characters/enemies/samishi/samishi.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const FIRE_BARRIER := preload("res://systems/combat/fire_barrier.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const BARS := preload("res://ui/enemy_bars/enemy_bars.tscn")
const FLOP := preload("res://characters/enemies/enma/enma_belly_flop.tres")
const SHRINE := preload("res://levels/map/shrine_checkpoint.gd")
const FAR := Vector3(0, 0.05, 60)
const NEAR := Vector3(0, 0.05, 6)
const BREATH := 0.5

var _root: Node3D
var _player: Player
var _balance: int
var _missions: Dictionary


func before_all() -> void:
	_balance = Money.balance
	_missions = Missions.save_state()


func after_all() -> void:
	Money.set_balance(_balance)
	Missions.load_state(_missions)


func before_each() -> void:
	seed(3)
	_root = Node3D.new()
	add_child_autofree(_root)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_player = PLAYER.instantiate()
	_player.position = FAR
	_root.add_child(_player)


func after_each() -> void:
	Input.action_release(&"forward")
	Engine.time_scale = 1.0
	get_tree().paused = false


func _box(at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	body.rotation.x = tilt
	_root.add_child(body)


func _keep_alive() -> void:
	_player.stats.set_current(9999.0, 9999.0)


func _put(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name


func _fight(scene: PackedScene, with_shot: bool) -> Dictionary:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var round := CylinderShape3D.new()
	round.radius = 12.0
	round.height = 12.0
	shape.shape = round
	arena.add_child(shape)
	_root.add_child(arena)
	var boss: Boss = scene.instantiate()
	boss.arena = arena
	_root.add_child(boss)
	var barrier: ArenaBarrier = FIRE_BARRIER.instantiate()
	barrier.boss = boss
	barrier.radius = 13.0
	if with_shot:
		var shot := Marker3D.new()
		shot.name = "Shot"
		shot.position = Vector3(3, 2, 9)
		barrier.add_child(shot)
	arena.add_child(barrier)
	var film: Cutscene = CUTSCENE.instantiate()
	_root.add_child(film)
	var bars := BARS.instantiate()
	_root.add_child(bars)
	await wait_physics_frames(6)
	return {"boss": boss, "film": film, "bars": bars}


func _bar(fight: Dictionary) -> Object:
	return fight.bars._boss_bar if is_instance_valid(fight.bars._boss_bar) else null


func _boss_moves(boss: Boss) -> bool:
	return boss.state_machine.process_mode != Node.PROCESS_MODE_DISABLED


func test_the_boss_bar_and_the_first_attack_wait_for_the_intro(scene: PackedScene = use_parameters([MEZU, ENMA])) -> void:
	Missions.load_state({"active": ["jigoku_no_shima"]})
	var fight := await _fight(scene, true)
	var film: Cutscene = fight.film
	_put(NEAR)
	var end := Time.get_ticks_msec() + 22000
	var began := false
	var early := 0
	while Time.get_ticks_msec() < end and not (began and not film.is_playing()):
		began = began or film.is_playing()
		early += int(_bar(fight) != null)
		await get_tree().process_frame
	assert_true(began, "the intro played")
	assert_lte(early, 1, "no bar before the intro is over")
	var bar := _bar(fight)
	var waited := 0.0
	while not _boss_moves(fight.boss) and waited < 3.0:
		await get_tree().physics_frame
		waited += 1.0 / 60.0
		bar = bar if bar != null else _bar(fight)
		assert_eq(fight.boss.anim_player.current_animation, "idle", "stands while the player gets the camera back")
	assert_between(waited, BREATH, 1.5, "a breath before it moves")
	assert_not_null(bar, "the bar is there before the boss moves")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(fight.boss) != &"Idle", 1.0), "then it fights")
	assert_eq(_bar(fight), bar, "still the same bar")


func test_a_second_visit_shows_the_bar_at_once() -> void:
	var fight := await _fight(MEZU, true)
	_put(NEAR)
	assert_true(await Fixtures.wait_for(get_tree(), fight.film.is_playing, 4.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _bar(fight) != null, 22.0))
	for i in 60 * 5:
		_put(FAR)
		_keep_alive()
		await get_tree().physics_frame
	assert_null(_bar(fight), "gone with the fight")
	_put(NEAR)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _bar(fight) != null, 0.3))
	assert_true(_boss_moves(fight.boss))
	assert_false(fight.film.is_waiting() or fight.film.is_playing())


func _enma(yaw := 0.0) -> EnmaBoss:
	Missions.load_state({"active": []})
	var enma: EnmaBoss = ENMA.instantiate()
	enma.rotation.y = yaw
	_root.add_child(enma)
	await wait_physics_frames(5)
	return enma


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_enma_stops_the_player_on_every_side(yaw: float = use_parameters([0.0, PI / 2.0, PI])) -> void:
	var enma := await _enma(yaw)
	_put(Vector3(0, 0.05, -6))
	_player.run_toggled = true
	var closest := INF
	var highest := 0.0
	Input.action_press(&"forward")
	for i in 150:
		_player.spring_arm_pivot.rotation.y = PI
		await get_tree().physics_frame
		closest = minf(closest, _flat(_player.global_position, enma.global_position))
		highest = maxf(highest, _player.global_position.y)
		if i == 80:
			assert_lt(closest, 3.2, "he did walk up to him")
	assert_gt(closest, 1.6, "never under the belly")
	assert_lt(highest, 0.4, "never lifted")
	assert_almost_eq(_flat(enma.global_position, Vector3.ZERO), 0.0, 0.05, "Enma is not pushed")


func test_enma_lies_down_on_the_player_and_lets_him_out() -> void:
	Missions.load_state({"active": ["jigoku_no_shima"]})
	var enma: EnmaBoss = ENMA.instantiate()
	_root.add_child(enma)
	await wait_physics_frames(5)
	_put(Vector3(0.2, 0.05, -2.8))
	_keep_alive()
	watch_signals(_player.hurtbox)
	enma.use_attack(FLOP)
	enma.state_machine.change_state(&"Attack")
	var fastest := 0.0
	var highest := 0.0
	var last := _player.global_position
	var out_at := -1.0
	for i in 200:
		await get_tree().physics_frame
		_keep_alive()
		fastest = maxf(fastest, _flat(_player.global_position, last) * 60.0)
		highest = maxf(highest, _player.global_position.y)
		last = _player.global_position
		if i > 85 and enma._lying() > 0.9 and enma._way_off_him(_player.global_position, enma._lying()).length() < EnmaBoss.TOUCH and out_at < 0.0:
			out_at = i / 60.0
	assert_signal_emitted(_player.hurtbox, "hit_received", "the flop still hits")
	assert_between(out_at, 0.0, 2.6, "slid out from under him")
	assert_lt(fastest, 20.0, "not thrown")
	assert_lt(highest, 1.0, "not launched")
	assert_true(enma.get_collision_exceptions().is_empty(), "solid again")


func test_enma_can_be_hit_from_where_his_body_stops_the_player(weapon: StringName = use_parameters([&"", &"tanto", &"sword"])) -> void:
	Missions.load_state({"active": ["jigoku_no_shima"]})
	var enma: EnmaBoss = ENMA.instantiate()
	_root.add_child(enma)
	await wait_physics_frames(5)
	enma.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	enma.armor = 0.0
	if weapon != &"":
		_player.equip(weapon)
	_put(Vector3(0, 0.05, -3.2))
	_player.armature.rotation.y = PI
	_player.spring_arm_pivot.rotation.y = PI
	Input.action_press(&"forward")
	await wait_physics_frames(40)
	Input.action_release(&"forward")
	await wait_physics_frames(10)
	var before := enma.stats.current_health
	_player.state_machine.change_state(&"Attack")
	await wait_physics_frames(60)
	assert_lt(enma.stats.current_health, before, "%s reaches him" % weapon)


func _hunter(scene: PackedScene, at: Vector3) -> Prowler:
	var enemy: Prowler = scene.instantiate()
	enemy.position = at
	enemy.aggro_range = 30.0
	enemy.leash_distance = 60.0
	_root.add_child(enemy)
	await wait_physics_frames(3)
	enemy.state_machine.change_state(&"Chase")
	return enemy


func _strikes(enemy: Prowler, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		_keep_alive()
		await get_tree().physics_frame
		if _state(enemy) == &"Attack":
			return true
	return false


func test_no_attack_at_a_player_on_the_floor_above(scene: PackedScene = use_parameters([SAMISHI, AKANAME, GAKI])) -> void:
	_box(Vector3(0, 3.4, 0), Vector3(5, 0.3, 5))
	_put(Vector3(0, 3.6, 0))
	var enemy := await _hunter(scene, Vector3(0.6, 0.02, 0.6))
	assert_false(await _strikes(enemy, 6.0), "leaves the air alone")
	assert_eq(_state(enemy), &"Chase", "still after him")
	_put(Vector3(0, 0.05, 0))
	assert_true(await _strikes(enemy, 8.0), "strikes once he is down")


func test_attacks_go_on_along_a_slope(scene: PackedScene = use_parameters([SAMISHI, AKANAME, GAKI])) -> void:
	var tilt := deg_to_rad(33.0)
	_box(Vector3(0, 0, 0), Vector3(30, 1, 30), tilt)
	var up := Vector3(0, cos(tilt), sin(tilt))
	var along := Vector3(0, -sin(tilt), cos(tilt))
	_put(up * 0.6 - along * 4.0)
	var enemy := await _hunter(scene, up * 0.7 - along)
	assert_true(enemy.is_level(_player.global_position), "a slope is no floor above")
	assert_true(await _strikes(enemy, 10.0))


func test_praying_fills_stamina_and_health() -> void:
	var shrine := StaticBody3D.new()
	shrine.set_script(SHRINE)
	shrine.shrine_id = &"test_shrine"
	_root.add_child(shrine)
	shrine.global_position = Vector3(0, 0, 58.6)
	await wait_physics_frames(5)
	_player.stats.set_current(20.0, 5.0)
	_player.stats._regen_wait = 60.0
	watch_signals(_player.stats)
	shrine.start_dialogue(_player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.stats.current_stamina >= _player.stats.get_stat(StatNames.MAX_STAMINA), 4.0), "stamina full")
	assert_signal_emitted(_player.stats, "stamina_changed", "the bar is told")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _player.stats.current_health >= _player.stats.get_stat(StatNames.MAX_HEALTH), 4.0), "health full")


func test_the_last_hit_is_slow_and_time_comes_back() -> void:
	await wait_physics_frames(3)
	_player.stats.take_damage(9999.0)
	assert_lt(Engine.time_scale, 0.5)
	await wait_physics_frames(6)
	assert_true(_player.armature.visible, "the fall can be seen")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Engine.time_scale == 1.0, 2.0))
	assert_true(_player.armature.visible, "he lies there a moment before the cubes")
	var lying := 1.0
	while _player.armature.visible and _player.state_machine.current_state.name == &"Dead":
		lying = float(_player.anim_tree.get("parameters/Act/blend_amount"))
		await get_tree().process_frame
	assert_gt(lying, 0.95, "still down when the cubes come")


func test_leaving_or_pausing_in_the_slow_moment_ends_it(pause: bool = use_parameters([true, false])) -> void:
	await wait_physics_frames(3)
	_player.stats.take_damage(9999.0)
	assert_lt(Engine.time_scale, 0.5)
	if pause:
		get_tree().paused = true
	else:
		_player.free()
	assert_eq(Engine.time_scale, 1.0)
