extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const GAME_SCENE := preload("res://game.tscn")
const SHOP_SCENE := preload("res://shop/shop.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const WAYPOINT := preload("res://ui/waypoint/waypoint.tscn")
const FARMER := preload("res://characters/npcs/farmer.tscn")
const TETSU := preload("res://characters/npcs/tetsu.tscn")
const YOHEI := preload("res://characters/npcs/yohei.tscn")
const MITSU := preload("res://characters/npcs/mitsu.tscn")
const GENZO := preload("res://characters/npcs/genzo.tscn")
const KAIRI := preload("res://characters/npcs/kairi.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const SAMISHI := preload("res://characters/enemies/samishi/samishi.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const MUSIC := preload("res://assets/music/melting.mp3")
const SHORE_TEXT := "Clear the monsters off the west beach"
const BONES_TEXT := "Defeat the Samishi monsters in the pass for their bones"
const OLD_STORY: Array[StringName] = [&"where_am_i", &"seek_the_elder", &"lost_kairi", &"field_work", &"sticky_situation", &"broken_twig", &"splinter", &"find_joen", &"the_seal", &"warden", &"the_summit", &"jigoku_no_shima", &"the_truth"]
const OLD_STEPS := {&"lost_kairi": 3, &"sticky_situation": 2, &"find_joen": 3}
const NEW_QUESTS := {&"shore_pests": &"field_work", &"tetsus_charm": &"find_joen", &"caged_spirits": &"warden"}

class Spot extends Node3D:
	var spot_id := &"test_spot"
	var open := false
	func is_interactable() -> bool:
		return not open

var _root: Node3D
var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	Money.set_balance(0)
	Missions.load_state({"active": []})
	_root = Node3D.new()
	add_child_autofree(_root)


func after_each() -> void:
	Missions.load_state({"active": []})
	Inventory.load_state({})
	Money.set_balance(0)
	if Dialogue.active:
		Dialogue.hide_dialogue()
	get_tree().paused = false


func _add(scene: PackedScene, at := Vector3.ZERO) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.position = at
	_root.add_child(node)
	return node


func _add_player() -> void:
	_player = _add(PLAYER_SCENE)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _talk(npc: NPC, pick := 0) -> Array[String]:
	var pages: Array[String] = []
	npc.start_dialogue(_player)
	npc.begin_talking()
	while Dialogue.active:
		pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(pick)
	Missions._popups.clear()
	return pages


func _kill(enemy: Enemy) -> void:
	enemy.stats.take_damage(100000.0)


func _step(kind: MissionStep.Kind, target: StringName) -> MissionStep:
	var step := MissionStep.new()
	step.kind = kind
	step.target = target
	return step


func test_kills_count_up_and_only_the_last_moves_on() -> void:
	Missions.load_state({"active": ["shore_pests"]})
	watch_signals(Missions)
	assert_eq(Missions.step_text(&"shore_pests", 0), SHORE_TEXT + " (0/5)")
	assert_eq(Missions.step_text(&"shore_pests", 1), "Tell the Farmer the beach is clear")
	Missions.defeated(&"gaki")
	assert_eq(Missions.progress(&"shore_pests"), 0)
	for i in 4:
		_kill(_add(AKANAME))
	assert_signal_emit_count(Missions, "changed", 4)
	assert_eq(Missions.step_text(&"shore_pests", 0), SHORE_TEXT + " (4/5)")
	assert_eq(Missions.step_number(&"shore_pests"), 0)
	_kill(_add(AKANAME))
	assert_eq(Missions.step_number(&"shore_pests"), 1)
	assert_eq(Missions.progress(&"shore_pests"), 0)
	assert_eq(Missions.step_text(&"shore_pests", 0), SHORE_TEXT)


func test_counts_survive_a_save_and_clear_with_the_step() -> void:
	Missions.load_state({"active": ["shore_pests"]})
	for i in 3:
		Missions.defeated(&"akaname")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Missions.save_state()))
	assert_eq(saved["counts"], {"shore_pests": 3.0})
	Missions.load_state({"active": []})
	assert_eq(Missions.progress(&"shore_pests"), 0)
	Missions.load_state(saved)
	assert_eq(Missions.progress(&"shore_pests"), 3)
	Missions.defeated(&"akaname")
	Missions.defeated(&"akaname")
	assert_eq(Missions.step_number(&"shore_pests"), 1)
	assert_eq(Missions.save_state()["counts"], {})
	Missions.load_state({"active": ["shore_pests"], "counts": {"shore_pests": 99}})
	assert_eq(Missions.progress(&"shore_pests"), 4, "a bad count still needs a kill")


func test_a_group_of_regular_enemies_is_never_skipped() -> void:
	_add_player()
	Missions.load_state({"active": ["shore_pests"]})
	await wait_process_frames(3)
	assert_eq(Missions.step_number(&"shore_pests"), 0)
	assert_true(&"shore_pests" in Missions.active())


func test_bones_always_drop_while_tetsu_wants_them() -> void:
	Missions.load_state({"active": ["tetsus_charm"]})
	assert_true(Missions.is_collecting(&"samishi_bone"))
	assert_false(Missions.is_collecting(&"gaki_tooth"))
	for i in 3:
		assert_eq(Missions.step_text(&"tetsus_charm", 0), "%s (%d/3)" % [BONES_TEXT, i])
		var samishi: Enemy = _add(SAMISHI)
		samishi.drop_chance = 0.0
		_kill(samishi)
	assert_eq(Inventory.count(&"samishi_bone"), 3)
	assert_eq(Missions.step_number(&"tetsus_charm"), 1)
	assert_eq(Missions.step_text(&"tetsus_charm", 1), "Bring the bones to Tetsu")
	assert_false(Missions.is_collecting(&"samishi_bone"))
	var last: Enemy = _add(SAMISHI)
	last.drop_chance = 0.0
	_kill(last)
	assert_eq(Inventory.count(&"samishi_bone"), 3)


func test_farmer_flow_from_field_work_to_foul_water() -> void:
	_add_player()
	var farmer: NPC = _add(FARMER)
	await wait_process_frames(2)
	const BUSY := "It's about to be harvest time. I need to get back to work. [Goodbye]"
	Missions.load_state({"active": ["lost_kairi"], "done": ["where_am_i", "seek_the_elder"]})
	assert_eq(_talk(farmer), [BUSY] as Array[String])
	Missions.load_state({"active": ["field_work"], "done": ["lost_kairi"]})
	assert_eq(_talk(farmer), ["Before I send you to Cedar, I need a hand. Filthy things crawl up the west beach and eat my crops. Clear out five of them, and we'll talk about Cedar. [I'll clear them out]"] as Array[String])
	assert_true(Missions.is_done(&"field_work"))
	assert_eq(Missions.active(), [&"shore_pests"] as Array[StringName], "Cedar's mission not offered yet")
	assert_eq(_talk(farmer), [BUSY] as Array[String])
	for i in 5:
		Missions.defeated(&"akaname")
	var pages := _talk(farmer)
	assert_eq(pages.size(), 2)
	assert_eq(pages[0], "The beach is quiet again. Thank you. But come and look at my rice. [What happened?]")
	assert_string_contains(pages[1], "Follow the stream and drive it out.")
	assert_true(Missions.is_done(&"shore_pests"))
	assert_eq(Missions.active(), [&"foul_water"] as Array[StringName])
	assert_eq(Inventory.count(&"tree_sap"), 0, "Cedar comes later")
	assert_eq(Money.balance, 60)


func test_tetsu_flow_from_joen_to_the_charm() -> void:
	_add_player()
	_add(MEZU, Vector3(0, 0, 200))
	var tetsu: NPC = _add(TETSU)
	await wait_process_frames(2)
	Missions.load_state({"active": ["find_joen"], "steps": {"find_joen": 2}})
	var pages := _talk(tetsu)
	assert_eq(pages.size(), 2)
	assert_eq(pages[1], "You want to know why you're here. Enma can tell you, up on the summit. But Mezu guards the pass, and plain steel won't scare him. Bring me three Samishi bones from the pass. I'll forge a charm from them. [I'll get them]")
	assert_eq(Missions.active(), [&"tetsus_charm"] as Array[StringName])
	Inventory.add(&"samishi_bone", 2)
	assert_eq(Missions.step_number(&"tetsus_charm"), 0)
	Inventory.add(&"samishi_bone", 3)
	assert_eq(Missions.step_number(&"tetsus_charm"), 1)
	assert_eq(_talk(tetsu), ["Good, strong bones. Here, keep this charm close. Now go show Mezu you aren't afraid. [Goodbye]"] as Array[String])
	assert_true(Missions.is_done(&"tetsus_charm"), "one talk hands over all three")
	assert_eq(Inventory.count(&"samishi_bone"), 2)
	assert_eq(Inventory.mission_items(), {&"bone_charm": 1})
	assert_true(&"the_seal" in Missions.active())


func test_selling_the_bones_first_never_blocks_the_charm() -> void:
	Inventory.add(&"samishi_bone", 3)
	Missions.load_state({"active": ["tetsus_charm"]})
	assert_eq(Missions.step_number(&"tetsus_charm"), 1)
	Inventory.remove(&"samishi_bone", 2)
	Missions.talked_to(&"tetsu")
	assert_true(Missions.is_done(&"tetsus_charm"))
	assert_eq(Inventory.count(&"samishi_bone"), 0)
	assert_eq(Inventory.count(&"bone_charm"), 1)


func test_confessions_and_open_shops() -> void:
	_add_player()
	var shop := _add_shop()
	var lines := {
		_add(YOHEI): "I sold medicine to the sick. It was only colored water.",
		_add(MITSU): "I sold swords to both sides of a war, and I prayed it would never end.",
		_add(GENZO): "I drank away everything my family had. Then I drank away my family.",
	}
	var farmer: NPC = _add(FARMER)
	var kairi: NPC = _add(KAIRI)
	await wait_process_frames(2)
	Missions.load_state({"active": [], "done": OLD_STORY.slice(0, 12).map(func(id: StringName) -> String: return String(id))})
	Missions._popups.clear()
	for merchant: NPC in lines:
		assert_eq(_talk(merchant, 1), ["%s [Shop, Goodbye]" % merchant.prompt] as Array[String])
	Missions._active.erase(&"the_truth")
	Missions._done.append(&"the_truth")
	for merchant: NPC in lines:
		assert_eq(_talk(merchant, 1), ["%s [Shop, Goodbye]" % lines[merchant]] as Array[String])
		assert_false(shop.visible)
		_talk(merchant, 0)
		assert_true(shop.visible, "%s still sells" % merchant.name)
		shop.close()
		get_tree().paused = false
	assert_eq(_talk(farmer), ["One winter my storehouse was full, and my neighbors were starving. I told them I had nothing. [Goodbye]"] as Array[String])
	assert_eq(_talk(kairi), ["Papa says everyone here did something bad once. You helped me, so I don't care what you did. [Goodbye]"] as Array[String])


func _add_shop() -> Node:
	var shop := SHOP_SCENE.instantiate()
	_root.add_child(shop)
	return shop


func _add_tracker() -> Control:
	var hud := HUD.instantiate()
	_root.add_child(hud)
	return hud.get_node("MissionTracker")


func test_tracker_number_updates_without_replaying() -> void:
	var tracker := _add_tracker()
	Missions.load_state({"active": ["shore_pests"]})
	await wait_seconds(0.2)
	var words: Label = tracker.get_node("Lines/Objective/Text")
	Missions.defeated(&"akaname")
	await wait_process_frames(2)
	assert_eq(words.text, SHORE_TEXT + " (1/5)", "changes while sliding in")
	tracker._tween.kill()
	tracker._rest(&"shore_pests", 0)
	var tween: Tween = tracker._tween
	Missions.defeated(&"akaname")
	await wait_process_frames(2)
	assert_eq(words.text, SHORE_TEXT + " (2/5)")
	assert_eq(tracker._tween, tween, "no new animation")
	assert_eq(words.visible_ratio, 1.0)


func test_tracker_counts_bones_and_keeps_up_mid_animation() -> void:
	var tracker := _add_tracker()
	Missions.load_state({"active": ["tetsus_charm"]})
	await wait_process_frames(3)
	var words: Label = tracker.get_node("Lines/Objective/Text")
	Inventory.add(&"samishi_bone", 1)
	await wait_process_frames(2)
	assert_eq(words.text, BONES_TEXT + " (1/3)")
	Missions.load_state({"active": ["shore_pests"]})
	await wait_process_frames(3)
	assert_false(words.text.contains("beach"), "bones still sliding out")
	Missions.defeated(&"akaname")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return words.text == SHORE_TEXT + " (1/5)", 3.0), "slides in with the new number")
	for i in 4:
		Missions.defeated(&"akaname")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return words.text == "Tell the Farmer the beach is clear", 3.0))


func test_waypoint_picks_the_nearest_living_enemy() -> void:
	_add_player()
	var near: Enemy = _add(AKANAME, Vector3(10, 0, 0))
	var far: Enemy = _add(AKANAME, Vector3(30, 0, 0))
	var bones: Enemy = _add(SAMISHI, Vector3(0, 0, 40))
	for enemy: Enemy in [near, far, bones]:
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	Missions.load_state({"active": ["shore_pests"]})
	await wait_process_frames(2)
	assert_eq(waypoint.target(), near)
	near.global_position.x = 50.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return waypoint.target() == far, 2.0), "picks again as they move")
	far.stats.current_health = 0.0
	assert_eq(waypoint.find_target(Missions.current_step(&"shore_pests")), near)
	near.stats.current_health = 0.0
	assert_null(waypoint.find_target(Missions.current_step(&"shore_pests")))
	Missions.load_state({"active": ["tetsus_charm"]})
	assert_eq(waypoint.find_target(Missions.current_step(&"tetsus_charm")), bones)


func test_waypoint_finds_the_nearest_open_spot() -> void:
	_add_player()
	var near := Spot.new()
	var far := Spot.new()
	near.position.x = 5.0
	far.position.x = 20.0
	for spot: Spot in [far, near]:
		spot.add_to_group(&"mission_spot")
		_root.add_child(spot)
	var waypoint := WAYPOINT.instantiate()
	_root.add_child(waypoint)
	await wait_process_frames(2)
	var step := _step(MissionStep.Kind.TALK, &"test_spot")
	assert_eq(waypoint.find_target(step), near)
	near.open = true
	assert_eq(waypoint.find_target(step), far)
	far.open = true
	assert_null(waypoint.find_target(step))


func test_mezu_sleeps_until_the_seal_starts() -> void:
	Missions.load_state({"active": ["find_joen"]})
	var game := GAME_SCENE.instantiate()
	add_child_autofree(game)
	await wait_physics_frames(5)
	var player := game.get_node("Map/Player") as Player
	var mezu := game.get_node("Map/Pass/Mezu") as ArenaBoss
	var barrier: ArenaBarrier = mezu.arena.get_node("Barrier")
	var bars := game.find_child("EnemyBars", true, false)
	var cutscene := game.get_node("Cutscene") as Cutscene
	mezu.fight_music = MUSIC
	assert_eq(mezu.wakes_for, &"the_seal")
	player.global_position = mezu.global_position + mezu.global_basis.z * -4.0 + Vector3.UP * 0.3
	player.reset_physics_interpolation()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 3.0), "notice shows")
	assert_eq(Dialogue.text_label.text, "Mezu doesn't even look at you. Tetsu may know how to get his attention.")
	Dialogue.hide_dialogue()
	Dialogue.choice_made.emit(0)
	await wait_seconds(1.0)
	assert_true(mezu.player_in_arena())
	assert_false(Dialogue.active, "said once per visit")
	assert_eq(mezu.state_machine.current_state.name, &"Idle")
	assert_false(mezu.is_fighting())
	assert_false(mezu.can_be_locked_on())
	var health := mezu.stats.current_health
	player.hitbox.strike(mezu.hurtbox)
	assert_eq(mezu.stats.current_health, health, "a hit does nothing")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return Dialogue.active, 3.0), "a hit says it again")
	Dialogue.hide_dialogue()
	Dialogue.choice_made.emit(0)
	assert_false(mezu._music_playing)
	assert_false(barrier.is_up())
	assert_false(bars.shows_boss_bar())
	assert_false(cutscene.is_playing() or cutscene.is_waiting())
	Missions.start(&"the_seal")
	Missions._popups.clear()
	await wait_physics_frames(3)
	assert_true(mezu.is_fighting())
	assert_true(mezu.can_be_locked_on())
	assert_false(mezu.hurtbox.ignores_hits)
	assert_true(mezu._music_playing)
	assert_true(barrier.is_up())
	assert_true(await Fixtures.wait_for(get_tree(), cutscene.is_playing, 3.0), "intro plays")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not cutscene.is_playing(), 20.0))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return mezu.state_machine.current_state.name != &"Idle", 2.0), "fights after a breath")
	_kill(mezu)
	Missions._popups.clear()
	await wait_physics_frames(5)
	assert_false(mezu.can_be_locked_on(), "a dead boss is no target")
	assert_false(mezu.hurtbox.monitorable, "nor can it be hit")


func test_mezu_is_awake_in_old_saves_and_alone() -> void:
	var mezu: ArenaBoss = MEZU.instantiate()
	autofree(mezu)
	assert_eq(mezu.wakes_for, &"")
	assert_true(mezu.is_awake(), "fights in scenes without the story")
	mezu.wakes_for = &"the_seal"
	assert_false(mezu.is_awake())
	Missions.load_state({"active": ["the_seal"], "done": ["find_joen"]})
	assert_true(mezu.is_awake())
	assert_true(&"tetsus_charm" in Missions.active())
	Missions.load_state({"active": ["warden"], "done": ["find_joen", "the_seal"]})
	assert_true(mezu.is_awake())


func _old_saves() -> Array:
	var saves := []
	for i in OLD_STORY.size():
		var id := OLD_STORY[i]
		var done := OLD_STORY.slice(0, i).map(func(past: StringName) -> String: return String(past))
		for step in OLD_STEPS.get(id, 1):
			saves.append({"active": [String(id)], "done": done, "steps": {String(id): step}, "retrying": [], "tracked": ""})
	saves.append({"active": [], "done": OLD_STORY.map(func(past: StringName) -> String: return String(past)), "steps": {}, "retrying": [], "tracked": ""})
	return saves


func _do_step(id: StringName) -> void:
	var step := Missions.current_step(id)
	match step.kind:
		MissionStep.Kind.TALK:
			for npc_id in step.everyone:
				Missions.hear(npc_id)
			if step.everyone.is_empty():
				Missions.talked_to(step.target)
		MissionStep.Kind.GO_TO:
			Missions.reached(step.target)
		MissionStep.Kind.PICK_UP:
			Inventory.add(step.target, 1)
		MissionStep.Kind.ESCORT:
			Missions.escort_arrived(step.target, step.destination)
		MissionStep.Kind.DEFEAT:
			Missions.defeated(step.target)


func test_every_old_save_stage_can_reach_the_end() -> void:
	var farmer: NPC = _add(FARMER)
	await wait_process_frames(1)
	for save: Dictionary in _old_saves():
		var stage := "%s step %s" % [save["active"], save["steps"]]
		Inventory.load_state({})
		Missions.load_state(save)
		for id: String in save["active"]:
			assert_true(StringName(id) in Missions.active(), "%s kept" % stage)
		for quest: StringName in NEW_QUESTS:
			assert_eq(quest in Missions.active(), String(NEW_QUESTS[quest]) in save["done"], "%s: %s" % [stage, quest])
		var tries := 0
		while tries < 100 and not (Missions.active().is_empty() and Missions.is_done(&"the_truth")):
			tries += 1
			for id in Missions.active():
				if id in Missions.active():
					_do_step(id)
			if farmer.can_offer_mission() and not farmer._offer_locked():
				Missions.start(farmer.gives_mission)
			if Missions.is_done(&"seek_the_elder"):
				Missions.start(&"lost_kairi")
		for id in OLD_STORY + (NEW_QUESTS.keys() as Array):
			assert_true(Missions.is_done(id), "%s: %s finished" % [stage, id])
		assert_true(Missions.is_done(&"lantern_night"), "%s: the last night too" % stage)
	Missions.load_state({"active": []})


func test_save_keys_stay_the_same() -> void:
	Missions.load_state({"active": ["the_seal"], "done": ["find_joen"]})
	assert_eq(Save._systems["missions"], Missions)
	for key: String in ["active", "done", "steps", "retrying", "tracked"]:
		assert_has(Missions.save_state(), key)
