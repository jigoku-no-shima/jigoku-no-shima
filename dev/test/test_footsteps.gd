extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const PLACES: Dictionary[String, Array] = {
	"beach": [Vector2(214, 462), &"sand"],
	"village street": [Vector2(209, 411), &"dirt"],
	"village square": [Vector2(214, 378), &"dirt"],
	"meadow by the village": [Vector2(180, 400), &"grass"],
	"meadow by the farm": [Vector2(270, 400), &"grass"],
	"farm yard": [Vector2(292, 353), &"dirt"],
	"forest path": [Vector2(107, 290), &"dirt"],
	"forest beside the path": [Vector2(85, 300), &"forest"],
	"deep forest": [Vector2(100, 200), &"forest"],
	"Cedar's clearing": [Vector2(134, 254), &"grass"],
	"road in the Pass": [Vector2(262, 299), &"dirt"],
	"Pass beside the road": [Vector2(280, 270), &"dry_grass"],
	"upper Pass": [Vector2(400, 290), &"dry_grass"],
	"Mitsu's camp": [Vector2(325, 315), &"sand"],
	"mountain": [Vector2(240, 117), &"stone"],
	"summit trail": [Vector2(255, 132), &"dirt"],
	"bathhouse hall": [Vector2(108, 376), &"stone"],
	"in front of the bathhouse": [Vector2(108, 386), &"dirt"],
}


class FakeTerrain extends RefCounted:
	var corners: Dictionary[Vector2, Vector3] = {}

	func get_texture_id(at: Vector3) -> Vector3:
		return corners.get(Vector2(at.x, at.z), Vector3(NAN, NAN, NAN))


func _put(player: Player, at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await wait_physics_frames(15)


func test_each_place_has_its_own_step() -> void:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(4)
	var player: Player = map.get_node(^"Player")
	var terrain: Object = map.get_node(^"Terrain3D").get(&"data")
	for place in PLACES:
		var spot: Vector2 = PLACES[place][0]
		var at := Vector3(spot.x, 0.0, spot.y)
		at.y = terrain.get_surface_height(at)
		await _put(player, at)
		assert_true(player.is_on_floor(), place)
		assert_eq(player._floor_sound(), player.get("step_%s_sound" % PLACES[place][1]), "%s: %s" % [place, player._ground()])
		assert_eq(player._floor_bus(), &"SFX", place)
	await _put(player, (map.get_node(^"Bathhouse/ChangingRoom/Floor") as Node3D).global_position + Vector3.UP * 0.27)
	assert_eq(player._floor_sound(), player.step_wood_sound, "changing room")
	await _put(player, (map.get_node(^"Summit/Trail/Ash/Ash1") as Node3D).global_position + Vector3.UP * 0.6)
	assert_eq(player._ground(), &"ash")
	assert_eq(player._floor_sound(), player.step_ash_sound, "ash heap")
	var before := map.find_children("*", "GPUParticles3D", false, false).size()
	player._play_step()
	assert_gt(map.find_children("*", "GPUParticles3D", false, false).size(), before, "ash flies up")
	await _put(player, Vector3(383, 41.1, 232))
	assert_eq(player._floor_sound(), player.step_stone_sound, "cave")
	assert_eq(player._floor_bus(), &"Cave", "the cave echoes")
	player._play_step()
	assert_eq(player._sfx[&"step"].bus, &"Cave")
	player._play_sfx(&"eat", player.eat_sound)
	assert_eq(player._sfx[&"eat"].bus, &"SFX", "only the feet echo")
	await _put(player, Vector3(214, 2, 462))
	player._play_step()
	assert_eq(player._sfx[&"step"].bus, &"SFX", "dry again outside")


func test_the_ground_seen_most_wins_where_two_meet() -> void:
	var player: Player = autofree(Player.new())
	var terrain := FakeTerrain.new()
	for blend: Array in [[0.2, &"grass"], [0.8, &"sand"]]:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			terrain.corners[corner] = Vector3(0, 7, blend[0])
		assert_eq(player._terrain_ground(terrain, Vector3(0.5, 3, 0.5)), blend[1])
	for corner: Vector2 in terrain.corners:
		terrain.corners[corner] = Vector3(3 if corner.x < 0.5 else 5, 0, 0)
	assert_eq(player._terrain_ground(terrain, Vector3(0.3, 3, 0.5)), &"forest")
	assert_eq(player._terrain_ground(terrain, Vector3(0.7, 3, 0.5)), &"dry_grass", "not the corner behind him")
	terrain.corners.clear()
	assert_eq(player._terrain_ground(terrain, Vector3(0.7, 3, 0.5)), &"dirt", "a hole or the edge of the map")


func test_the_echo_obeys_the_effects_slider_and_touches_nothing_else() -> void:
	var cave := AudioServer.get_bus_index(&"Cave")
	assert_eq(AudioServer.get_bus_send(cave), &"SFX")
	assert_true(AudioServer.get_bus_effect(cave, 0) is AudioEffectReverb)
	assert_gt(cave, AudioServer.get_bus_index(&"SFX"))
	for bus: StringName in [&"SFX", &"Music", &"Ambience", &"Master"]:
		for i in AudioServer.get_bus_effect_count(AudioServer.get_bus_index(bus)):
			assert_false(AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), i) is AudioEffectReverb, bus)
