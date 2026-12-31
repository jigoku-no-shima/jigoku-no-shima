extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const GENZO := preload("res://characters/npcs/genzo.tscn")
const SHOP_SCENE := preload("res://shop/shop.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const CAVE_UNSEAL := preload("res://levels/map/cave_unseal.gd")
const SHOT := Transform3D(Basis(), Vector3(0, 6, 12))

var _root: Node3D
var _missions: Dictionary
var _inventory: Dictionary
var _money: Dictionary
var _effects := 0


func before_all() -> void:
	_missions = Missions.save_state()
	_inventory = Inventory.save_state()
	_money = Money.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state(_inventory)
	Money.load_state(_money)


func before_each() -> void:
	Missions.load_state({"active": []})
	_effects = 0
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160, 1, 160)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_root.add_child(body)


func after_each() -> void:
	Dialogue.hide_dialogue()
	for label in Dialogue.option_box.get_children():
		label.free()
	get_tree().paused = false
	Missions.load_state({"active": []})


func _arena(size: Vector3) -> Area3D:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	arena.add_child(shape)
	_root.add_child(arena)
	return arena


func _player(checkpoint: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	_root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	player.set_checkpoint(checkpoint)
	assert_true(await wait_until(player.is_on_floor, 2.0), "player landed")
	return player


func _boss(scene: PackedScene, at: Vector3, arena: Area3D) -> Boss:
	var boss: Boss = scene.instantiate()
	boss.position = at
	boss.arena = arena
	_root.add_child(boss)
	await wait_physics_frames(5)
	return boss


func _cutscene() -> Cutscene:
	var cutscene: Cutscene = CUTSCENE.instantiate()
	_root.add_child(cutscene)
	watch_signals(cutscene)
	return cutscene


func _effect() -> float:
	_effects += 1
	return 0.0


func _state(machine: StateMachine) -> StringName:
	return machine.current_state.name if machine.current_state != null else &""


func _kill(target: Node) -> void:
	target.stats.take_damage(target.stats.get_stat(StatNames.MAX_HEALTH))


func _press_enter() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	get_viewport().push_input(key)


func _close_popups() -> void:
	var clear := func() -> bool:
		Fixtures.close_popup()
		return not Dialogue.active and not Missions.has_popups()
	assert_true(await Fixtures.wait_for(get_tree(), clear, 15.0), "popups closed")


func _wait_respawn(player: Player) -> void:
	var back := func() -> bool: return _state(player.state_machine) != &"Dead"
	assert_true(await Fixtures.wait_for(get_tree(), back, player.death_linger + 2.0), "respawned")


func _boss_down(boss: Boss) -> bool:
	return not is_instance_valid(boss) or not boss.is_alive()


func test_trade_kill_keeps_boss_beaten_and_plays_queued_cutscene(player_first: bool = use_parameters([true, false])) -> void:
	var player := await _player(Vector3(-4, 0.05, 0))
	var boss: ArenaBoss = await _boss(MEZU, Vector3(5, 0, 0), _arena(Vector3(30, 6, 30)))
	Missions.load_state({"active": ["the_seal"]})
	await wait_process_frames(2)
	assert_true(&"the_seal" in Missions.active(), "fight still on")
	assert_false(Missions.has_popups())
	var cutscene := _cutscene()
	watch_signals(boss)
	if player_first:
		_kill(player)
		_kill(boss)
	else:
		_kill(boss)
		_kill(player)
	assert_eq(_state(player.state_machine), &"Dead")
	assert_eq(_state(boss.state_machine), &"Dead")
	assert_signal_emit_count(boss, "beaten", 1)
	assert_true(Missions.is_done(&"the_seal"), "kill credited")
	cutscene.play(SHOT, _effect)
	await wait_seconds(1.0)
	assert_eq(_state(player.state_machine), &"Dead", "still down")
	assert_true(Missions.has_popups())
	assert_false(Fixtures.popup_shown(), "popups wait while the player is dead")
	assert_false(cutscene.is_playing(), "waits while the player is dead")
	assert_eq(_effects, 0)
	await _wait_respawn(player)
	await _close_popups()
	assert_true(_boss_down(boss), "respawn reset did not revive the boss")
	assert_eq(player.stats.current_health, player.stats.get_stat(StatNames.MAX_HEALTH))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _effects == 1 and not cutscene.is_playing(), 10.0), "cutscene ran after respawn")
	assert_signal_emit_count(cutscene, "finished", 1)
	if is_instance_valid(boss):
		assert_signal_emit_count(boss, "beaten", 1, "beaten only once")
	assert_true(Missions.is_done(&"the_seal"))


func test_player_dying_before_mezu_unseal_cutscene_still_plays_it_once() -> void:
	var player := await _player(Vector3(-4, 0.05, 0))
	var boss: ArenaBoss = await _boss(MEZU, Vector3(5, 0, 0), _arena(Vector3(30, 6, 30)))
	var cutscene := _cutscene()
	var seal := StaticBody3D.new()
	seal.position = Vector3(0, 0, -12)
	_root.add_child(seal)
	var seal_ref: WeakRef = weakref(seal)
	var unseal := Node3D.new()
	unseal.set_script(CAVE_UNSEAL)
	var shot := Marker3D.new()
	shot.name = &"Shot"
	unseal.add_child(shot)
	var flare := OmniLight3D.new()
	flare.name = &"Flare"
	unseal.add_child(flare)
	unseal.set(&"seal", seal)
	unseal.set(&"boss", boss)
	_root.add_child(unseal)
	_kill(boss)
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 2.0), "his own last scene first")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 12.0))
	var seen: int = get_signal_emit_count(cutscene, "finished")
	_kill(player)
	assert_eq(_state(player.state_machine), &"Dead")
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_waiting, 2.0), "cutscene queued while dead")
	assert_false(cutscene.is_playing())
	await _wait_respawn(player)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return get_signal_emit_count(cutscene, "finished") == seen + 1 and not cutscene.is_waiting(), 15.0), "cutscene played after respawn")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return seal_ref.get_ref() == null, 5.0), "seal removed")
	assert_signal_emit_count(cutscene, "finished", seen + 1, "only once")
	assert_false(get_tree().paused, "game running again")


func _start_stomp(boss: CedarBoss) -> void:
	boss.attack_anim = CedarBoss.STOMP
	boss.attack_duration = boss.stomp_duration
	boss.attack_hit_start = INF
	boss.attack_hit_end = INF
	boss.state_machine.change_state(&"Attack")
	await wait_physics_frames(2)
	assert_eq(_state(boss.state_machine), &"Attack")
	assert_true(boss.is_stomping())


func test_cedar_reset_cancels_a_pending_stomp() -> void:
	var player := await _player(Vector3(-4, 0.05, 0))
	var boss: CedarBoss = await _boss(CEDAR, Vector3(3, 0, 0), null)
	await _start_stomp(boss)
	boss.reset_fight()
	assert_eq(_state(boss.state_machine), &"Idle")
	await wait_seconds(boss.stomp_time() + 0.5)
	assert_lt(player.global_position.distance_to(Vector3(3, 0, 0)), boss.stomp_radius, "inside the stomp ring")
	assert_eq(player.stats.current_health, player.stats.get_stat(StatNames.MAX_HEALTH), "no stomp landed")
	assert_eq(_root.get_children().filter(func(node: Node) -> bool: return node is RootBurst).size(), 0, "no roots burst")


func test_cedar_stomp_pending_at_player_death_never_hits_after_respawn() -> void:
	var player := await _player(Vector3(-2, 0.05, 0))
	var boss: CedarBoss = await _boss(CEDAR, Vector3(3, 0, 0), null)
	await _start_stomp(boss)
	_kill(player)
	assert_eq(_state(boss.state_machine), &"Idle", "stood down")
	await _wait_respawn(player)
	assert_true(await wait_until(player.is_on_floor, 1.0), "back on the ground")
	await wait_seconds(boss.stomp_time() + 0.5)
	assert_lt(boss.horizontal_distance_to(player.global_position), boss.stomp_radius, "respawned inside the ring")
	assert_eq(player.stats.current_health, player.stats.get_stat(StatNames.MAX_HEALTH), "no stomp landed")


func test_root_burst_around_respawned_player_does_no_harm() -> void:
	var player := await _player(Vector3(-2, 0.05, 0))
	RootBurst.spawn(_root, Vector3(3, 0, 0), 8.0)
	await wait_seconds(RootBurst.RISE_TIME + RootBurst.HOLD_TIME)
	assert_eq(player.stats.current_health, player.stats.get_stat(StatNames.MAX_HEALTH))


func test_live_gozu_kill_opens_genzo_shop_with_popup_and_marker() -> void:
	var boss: ArenaBoss = await _boss(GOZU, Vector3(30, 0, 0), null)
	var genzo: NPC = GENZO.instantiate()
	genzo.position = Vector3(-10, 0, 0)
	_root.add_child(genzo)
	var shop: Node = SHOP_SCENE.instantiate()
	add_child_autofree(shop)
	var news := shop.get_node("MerchantNews")
	var marker := genzo.get_node("ShopMarker") as Sprite3D
	await wait_process_frames(2)
	assert_true(genzo.is_shop_closed(), "closed while Gozu stands")
	assert_false(marker.visible)
	_kill(boss)
	await wait_process_frames(2)
	assert_false(genzo.is_shop_closed(), "open once Gozu falls")
	var popups := Missions._popups.filter(func(popup: Dictionary) -> bool: return "Genzo's shop is open" in [popup.get("news"), popup["speaker"]])
	assert_eq(popups.size(), 1, "announced once")
	assert_true(marker.visible, "coin marker over Genzo")
	assert_eq(news.save_state(), {"unseen": ["genzo"]})
