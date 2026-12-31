extends GutTest

const Ambience := preload("res://levels/map/ambience/ambience.gd")
const AREAS := {
	"Beach": Vector3(168, 3, 464), "OpenShore": Vector3(20, 14, 480), "Grassland": Vector3(85, 6, 405), "Village": Vector3(214, 6, 378),
	"Farm": Vector3(290, 6, 360), "RiceFieldsDry": Vector3(338, 5, 372), "Forest": Vector3(150, 9, 320), "CedarClearing": Vector3(130, 15, 246),
	"Bathhouse": Vector3(108, 6, 362), "Pass": Vector3(290, 24, 300), "CaveWaterHall": Vector3(377, 43, 224), "CavePrison": Vector3(300, 45, 200),
	"CaveCrystals": Vector3(379, 46, 186), "CaveGlowWorms": Vector3(285, 55, 157), "CaveGarden": Vector3(245, 51, 205), "CaveColumns": Vector3(330, 46, 165),
	"CaveWayOut": Vector3(245, 56, 163), "Cave": Vector3(340, 43, 213), "Summit": Vector3(240, 60, 118),
}
const OUTDOORS := ["Beach", "OpenShore", "Grassland", "Village", "Farm", "RiceFieldsDry", "Forest", "Pass"]

var _map: Node3D
var _ambience: Ambience


func before_all() -> void:
	_map = load("res://levels/map/map.tscn").instantiate()
	add_child(_map)
	_ambience = _map.get_node("Ambience")


func after_all() -> void:
	_map.free()


func _bed(place: String, dusk: float, night: float) -> Array:
	return _ambience.get_node(place).beds(dusk, night).keys()


func test_every_area_is_found_where_it_stands() -> void:
	for area: String in AREAS:
		assert_eq(String(_ambience.zone_at(AREAS[area]).name), area)


func test_flooded_fields_sound_different() -> void:
	var fields := _map.get_node("RiceFields")
	fields.flooded = true
	assert_eq(String(_ambience.zone_at(AREAS["RiceFieldsDry"]).name), "RiceFieldsFlooded")
	fields.flooded = false


func test_day_and_night_differ_outdoors() -> void:
	for area: String in OUTDOORS:
		assert_ne(_bed(area, 0.0, 0.0), _bed(area, 0.0, 1.0), area)


func test_every_background_loops_and_every_player_uses_the_bus() -> void:
	for zone in _ambience.get_children():
		if zone is AmbienceZone:
			for bed: AudioStreamOggVorbis in zone.beds(0.3, 0.3):
				assert_true(bed.loop, bed.resource_path)
	for player in _ambience.find_children("*", "AudioStreamPlayer3D", true, false):
		assert_eq(player.bus, &"Ambience", player.name)


func test_every_call_has_sounds_and_a_place_that_exists() -> void:
	for call: AmbienceCall in _ambience.find_children("*", "AmbienceCall", true, false):
		assert_gt(call.sounds.size(), 0, call.name)
		assert_false(null in call.sounds, call.name)
		if call.source != null:
			assert_gt(call.source.find_children(call.source_name + "*", "Node3D", false, false).size(), 0, call.name)


func test_the_same_single_sound_never_comes_twice_in_a_row() -> void:
	var call: AmbienceCall = _ambience.get_node("Village/Sparrows")
	var last: AudioStream = null
	for i in 40:
		var next := call.next_sound()
		assert_ne(next, last)
		last = next


func test_backgrounds_cross_over_without_a_jump() -> void:
	_ambience.set_process(false)
	var forest: AmbienceZone = _ambience.get_node("Forest")
	var village: AmbienceZone = _ambience.get_node("Village")
	_ambience._wanted.assign(forest.beds(0.0, 0.0))
	for i in 300:
		_ambience._blend(1.0 / 60.0)
	_ambience._wanted.assign(village.beds(0.0, 0.0))
	var before := {}
	var worst := 0.0
	for i in 300:
		for bed: AudioStream in _ambience._beds:
			before[bed] = _ambience._beds[bed].volume_linear
		_ambience._blend(1.0 / 60.0)
		for bed: AudioStream in _ambience._beds:
			worst = maxf(worst, absf(_ambience._beds[bed].volume_linear - before.get(bed, 0.0)))
	assert_lt(worst, 0.04)
	assert_eq(_ambience._beds.keys(), village.beds(0.0, 0.0).keys())
	_ambience.set_process(true)


func test_leaving_the_game_gives_the_bus_back() -> void:
	var other := Ambience.new()
	other.day_night = _map.get_node("DayNight")
	add_child(other)
	other.free()
	assert_eq((AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Ambience"), 0) as AudioEffectAmplify).volume_db, 0.0)
