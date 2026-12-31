extends GutTest

const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const MISSION_SCREEN := preload("res://systems/missions/mission_screen.tscn")
const ENMA_BAR := preload("res://ui/boss_bar/enma_bar.tscn")
const COMMON_BAR := preload("res://ui/boss_bar/boss_bar.tscn")
const FILLED: Dictionary[String, Array] = {
	"res://levels/map/secrets/message_bottle.tscn": [&"pick_sound", &"strain_sound", &"pop_sound", &"unroll_sound", &"show_sound"],
	"res://levels/map/secrets/offering_jizo.tscn": [&"place_sound", &"clap_sound", &"glow_sound"],
	"res://levels/map/secrets/tanto_find.tscn": [&"tug_sound", &"free_sound", &"show_sound"],
	"res://levels/map/secrets/naginata_find.tscn": [&"tug_sound", &"free_sound", &"show_sound"],
	"res://ui/boss_bar/enma_bar.tscn": [&"arrive_sound", &"stamp_sound", &"rage_sound", &"fall_sound"],
	"res://ui/boss_bar/boss_bar.tscn": [&"arrive_sound", &"fall_sound"],
	"res://ui/hud/hud.tscn": [&"item_sound", &"low_sound"],
	"res://characters/player/character_1.tscn": [&"fall_sound"],
}


func test_every_slot_has_a_sound() -> void:
	for path in FILLED:
		var root: Node = (load(path) as PackedScene).instantiate()
		for slot: StringName in FILLED[path]:
			assert_not_null(root.get(slot), "%s in %s" % [slot, path])
		root.free()
	var screen := MISSION_SCREEN.instantiate()
	for part in ["OpenSound", "TrackSound", "StampSound"]:
		assert_not_null((screen.get_node(part) as AudioStreamPlayer).stream, part)
	screen.free()


func test_villagers_at_work_are_heard() -> void:
	for who in ["hisako", "farmer", "fisherman", "tetsu"]:
		var npc: Node = (load("res://characters/npcs/%s.tscn" % who) as PackedScene).instantiate()
		var work := npc.get_node(^"Work")
		assert_not_null(work.work_sound, who)
		assert_false((work.work_beats as Array).is_empty(), who)
		npc.free()


func test_the_heart_beats_after_a_hit_at_low_health_and_stops_when_healed() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var hud := HUD_SCENE.instantiate()
	add_child_autofree(hud)
	await wait_physics_frames(3)
	hud._on_health_changed(100.0, 100.0)
	hud._on_health_changed(60.0, 100.0)
	assert_null(hud._beating, "plenty of health left")
	hud._on_health_changed(20.0, 100.0)
	assert_true(hud._beating.is_running())
	await wait_seconds(1.2)
	assert_true(hud._low_audio.playing)
	hud._on_health_changed(25.0, 100.0)
	assert_true(hud._beating.is_running(), "still low")
	hud._on_health_changed(80.0, 100.0)
	assert_false(hud._beating.is_running(), "healed")


func test_enmas_seal_is_heard_when_it_lands() -> void:
	var bar := ENMA_BAR.instantiate()
	add_child_autofree(bar)
	bar.arrive()
	assert_eq(bar._voice.stream, bar.arrive_sound)
	await wait_seconds(0.8)
	assert_eq(bar._voice.stream, bar.arrive_sound)
	await wait_seconds(0.75)
	assert_eq(bar._voice.stream, bar.stamp_sound)
	assert_eq((bar.get_node(^"Seal") as Control).modulate.a, 1.0)


func test_a_common_bar_has_no_rage_sound() -> void:
	var bar := COMMON_BAR.instantiate()
	add_child_autofree(bar)
	bar.set_raging(true)
	assert_false(bar._voice.playing)


func test_the_limiter_sits_before_the_players_own_volume() -> void:
	assert_eq(AudioServer.get_bus_effect_count(0), 1)
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)
	assert_true(AudioServer.is_bus_effect_enabled(0, 0))
	var ambience := AudioServer.get_bus_index(&"Ambience")
	assert_true(AudioServer.get_bus_effect(ambience, 0) is AudioEffectAmplify)
	assert_eq(AudioServer.get_bus_send(ambience), &"Master")
