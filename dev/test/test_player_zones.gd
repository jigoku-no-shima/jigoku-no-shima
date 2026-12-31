extends GutTest

const ZONES: Array[String] = ["./Pass/Mood", "./Forest/Mood", "./Summit/Mood", "./Cave/Darkness"]
const WORLD := 1


func test_the_big_zones_see_the_player_and_not_the_world() -> void:
	var player: Player = load("res://characters/player/character_1.tscn").instantiate()
	var layer := player.collision_layer
	player.free()
	assert_eq(layer & WORLD, WORLD, "the player is still solid for everything else")
	var state := (load("res://levels/map/map.tscn") as PackedScene).get_state()
	var found := 0
	for i in state.get_node_count():
		if not str(state.get_node_path(i)) in ZONES:
			continue
		found += 1
		var mask := WORLD
		for n in state.get_node_property_count(i):
			if state.get_node_property_name(i, n) == &"collision_mask":
				mask = state.get_node_property_value(i, n)
		assert_eq(mask & WORLD, 0, "%s looks at every rock" % state.get_node_path(i))
		assert_ne(mask & layer, 0, "%s misses the player" % state.get_node_path(i))
	assert_eq(found, ZONES.size(), "all zones found")
