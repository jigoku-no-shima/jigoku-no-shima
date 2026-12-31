extends GutTest

const CROWS := preload("res://characters/animals/crow_spot.tscn")
const SHORE_BIRDS := preload("res://characters/animals/shore_bird_spot.tscn")
const CRABS := preload("res://characters/animals/crab_spot.tscn")
const BUTTERFLIES := preload("res://characters/animals/butterfly_spot.tscn")
const PLAYER := preload("res://characters/player/character_1.tscn")
const MAP := preload("res://levels/map/map.tscn")
const FROGS := preload("res://characters/animals/frog_spot.tscn")
const ALL: Array[PackedScene] = [CROWS, SHORE_BIRDS, CRABS, BUTTERFLIES, FROGS]
const NIGHT := 2
const MOST_ALIVE := 30
const ARENA_GAP := 30.0

var _root: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _day_night: Node


func before_each() -> void:
	seed(7)
	_root = Node3D.new()
	add_child_autofree(_root)
	var clock := GDScript.new()
	clock.source_code = "extends Node\nvar phase := 0\n"
	clock.reload()
	_day_night = Node.new()
	_day_night.set_script(clock)
	_day_night.name = "DayNight"
	_root.add_child(_day_night)
	_player = CharacterBody3D.new()
	_player.add_to_group(&"player")
	_player.position = Vector3(0, 0, 40)
	_root.add_child(_player)
	_camera = Camera3D.new()
	_root.add_child(_camera)
	_look_away()
	_camera.current = true


func _spot(scene: PackedScene) -> AnimalSpot:
	var spot: AnimalSpot = scene.instantiate()
	spot.get_node(^"Check").autostart = false
	_root.add_child(spot)
	spot.owner = _root
	spot._day_night = _day_night
	spot._look_around()
	return spot


func _look_away() -> void:
	_camera.look_at_from_position(Vector3(0, 2, 30), Vector3(0, 2, 60))


func _look_at_spot() -> void:
	_camera.look_at_from_position(Vector3(0, 2, 30), Vector3.ZERO)


func _step(spot: AnimalSpot, seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		for each in spot.animals():
			if each.is_processing():
				each._process(0.05)


func _come(spot: AnimalSpot, distance: float, speed: float) -> void:
	_player.position = Vector3(0, 0, distance)
	_player.velocity = Vector3(0, 0, -speed)
	for each in spot.animals():
		each.global_position = Vector3(each.global_position.x * 0.1, 0, minf(each.global_position.z, 0.0))
	spot.animals()[0].global_position = Vector3.ZERO
	spot._look_around()


func _all_gone(spot: AnimalSpot) -> bool:
	return spot.animals().all(func(each: Animal) -> bool: return each.gone)


func test_animals_only_decorate() -> void:
	for scene in ALL:
		var spot := _spot(scene)
		assert_eq(spot.animals().size(), spot.count)
		for each in spot.animals():
			for node: Node in [each] + each.find_children("*", "", true, false):
				assert_false(node is CollisionObject3D or node is CollisionShape3D, "%s collides" % node.name)
				assert_false(node.is_in_group(LockOnComponent.GROUP), "%s is lockable" % node.name)
				assert_false(node.has_method(&"save_state") or node.has_method(&"start_dialogue"), "%s saves or talks" % node.name)
				assert_eq(node.process_mode, Node.PROCESS_MODE_INHERIT, "%s ignores the pause" % node.name)


func test_running_scares_the_whole_flock() -> void:
	var spot := _spot(CROWS)
	_come(spot, 5.0, 7.5)
	assert_true(spot.animals().all(func(each: Animal) -> bool: return each.is_busy()))
	_step(spot, 1.5)
	for each in spot.animals():
		assert_gt(each.global_position.y, 1.0, "still low")
	_step(spot, 15.0)
	assert_true(_all_gone(spot))
	assert_false(spot.animals()[0].visible)


func test_a_slow_walker_gets_closer() -> void:
	var spot := _spot(SHORE_BIRDS)
	_come(spot, 5.0, 3.0)
	assert_false(spot.animals()[0].is_busy(), "scared at 5 m by a walker")
	_come(spot, 3.0, 3.0)
	assert_true(spot.animals()[0].is_busy(), "not scared at 3 m")


func test_birds_leave_before_the_player_arrives() -> void:
	for i in 10:
		var spot := _spot(CROWS)
		_come(spot, 5.8, 7.5)
		var bird := spot.animals()[0]
		for step in 16:
			_player.position.z -= 7.5 * 0.05
			bird._process(0.05)
			assert_gt(bird.global_position.distance_to(_player.position), 0.5, "player reached the bird")
		spot.free()


func test_crabs_dodge_a_runner() -> void:
	for i in 10:
		var spot := _spot(CRABS)
		_come(spot, 5.5, 7.5)
		var crab := spot.animals()[0]
		for step in 24:
			_player.position.z -= 7.5 * 0.05
			crab._process(0.05)
			if crab.visible:
				assert_gt(crab.global_position.distance_to(_player.position), 0.8, "player ran over the crab")
		spot.free()


func test_a_swing_nearby_scares() -> void:
	_player.free()
	var hero: Player = PLAYER.instantiate()
	hero.position = Vector3(0, 0, 40)
	_root.add_child(hero)
	await wait_physics_frames(3)
	_camera.current = true
	var spot := _spot(CROWS)
	hero.global_position = Vector3(0, 0, 8)
	spot.animals()[0].global_position = Vector3.ZERO
	spot._look_around()
	assert_false(spot.animals()[0].is_busy())
	hero.state_machine.change_state(&"Attack")
	spot._look_around()
	assert_true(spot.animals()[0].is_busy())


func test_flock_returns_later_and_unseen() -> void:
	var spot := _spot(CROWS)
	_come(spot, 5.0, 7.5)
	_step(spot, 16.0)
	_player.position = Vector3(0, 0, 40)
	spot._look_around()
	assert_true(_all_gone(spot), "came back at once")
	spot._away = 0.0
	_look_at_spot()
	spot._look_around()
	assert_true(_all_gone(spot), "came back in view")
	_look_away()
	spot._look_around()
	assert_false(spot.animals().any(func(each: Animal) -> bool: return each.gone))


func test_butterflies_only_by_day() -> void:
	var spot := _spot(BUTTERFLIES)
	_day_night.phase = NIGHT
	spot._look_around()
	_step(spot, 3.0)
	assert_true(_all_gone(spot))
	spot._look_around()
	assert_true(_all_gone(spot), "came back at night")
	_day_night.phase = 3
	spot._look_around()
	assert_false(_all_gone(spot))
	var late := BUTTERFLIES.instantiate() as AnimalSpot
	_day_night.phase = NIGHT
	_root.add_child(late)
	late._day_night = _day_night
	late._look_around()
	assert_eq(late.animals().size(), 0)


func test_the_rest_stay_at_night() -> void:
	_day_night.phase = NIGHT
	for scene: PackedScene in [CROWS, SHORE_BIRDS, CRABS]:
		var spot := _spot(scene)
		spot._look_around()
		assert_false(spot.animals().any(func(each: Animal) -> bool: return each.is_busy() or each.gone))


func test_nothing_lives_far_from_the_player() -> void:
	_player.position = Vector3(0, 0, 100)
	var spot := _spot(CRABS)
	assert_eq(spot.animals().size(), 0)
	_player.position = Vector3(0, 0, 45)
	spot._look_around()
	assert_eq(spot.animals().size(), spot.count)
	_player.position = Vector3(0, 0, 100)
	spot._look_around()
	assert_eq(spot.animals().size(), 0)


func test_crab_digs_in_and_comes_out() -> void:
	var spot := _spot(CRABS)
	var crab := spot.animals()[0]
	_come(spot, 4.0, 7.5)
	assert_true(crab.is_busy())
	_step(spot, 2.0)
	assert_false(crab.visible, "still above the sand")
	spot._look_around()
	_step(spot, 7.0)
	assert_false(crab.visible, "came out beside the player")
	_player.position = Vector3(0, 0, 30)
	_step(spot, 18.0)
	assert_true(crab.visible)


func test_pause_stops_them() -> void:
	var spot := _spot(CROWS)
	_come(spot, 2.0, 7.5)
	await wait_physics_frames(5)
	get_tree().paused = true
	var before := spot.animals()[0].global_position
	for i in 5:
		await get_tree().process_frame
	var after := spot.animals()[0].global_position
	get_tree().paused = false
	assert_eq(after, before)
	assert_true(spot.animals()[0].is_busy())


func test_map_spots() -> void:
	var map: Node3D = MAP.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(3)
	var spots: Array[AnimalSpot] = []
	spots.assign(map.find_children("*", "AnimalSpot", true, false))
	assert_gt(spots.size(), 0)
	for spot in spots:
		assert_almost_eq(spot.ground_height(spot.global_position), spot.global_position.y, 0.05, "%s off the ground" % map.get_path_to(spot))
		assert_not_null(spot._day_night)
		assert_not_null(spot._sea)
		var alive := 0
		for other in spots:
			if other.global_position.distance_to(spot.global_position) < AnimalSpot.SLEEP_DISTANCE:
				alive += other.count
		assert_lte(alive, MOST_ALIVE, "crowd at %s" % map.get_path_to(spot))
		for arena: String in ["Pass/MezuArena/Shape", "BossTriggerRoom/Shape", "Cave/GozuArena/Shape", "Summit/EnmaArena/Shape"]:
			assert_gt((map.get_node(arena) as Node3D).global_position.distance_to(spot.global_position), ARENA_GAP)


func test_a_spot_with_no_chance_stays_empty_until_the_next_visit() -> void:
	_player.position = Vector3(0, 0, 100)
	var spot := _spot(CROWS)
	spot.chance = 0.0
	_player.position = Vector3(0, 0, 45)
	for i in 20:
		spot._look_around()
	assert_eq(spot.animals().size(), 0)
	spot.chance = 1.0
	spot._look_around()
	assert_eq(spot.animals().size(), 0, "one roll per visit")
	_player.position = Vector3(0, 0, 100)
	spot._look_around()
	_player.position = Vector3(0, 0, 45)
	spot._look_around()
	assert_eq(spot.animals().size(), spot.count)


func test_a_crab_throws_sand_and_leaves_a_heap() -> void:
	var spot := _spot(CRABS)
	var crab := spot.animals()[0]
	var heap := crab.get_node(^"Digging/Heap") as MeshInstance3D
	assert_false(heap.visible)
	_come(spot, 1.5, 7.5)
	_step(spot, 0.1)
	assert_true(heap.is_visible_in_tree())
	assert_true((crab.get_node(^"Digging/Sand") as GPUParticles3D).emitting)
	_step(spot, 1.5)
	assert_false(crab.visible)
	assert_true(heap.is_visible_in_tree(), "the heap stays when the crab is gone")


func test_rice_frogs_vanish_only_between_the_plants() -> void:
	var paddy := Node3D.new()
	var plant := Node3D.new()
	plant.name = &"Rice1"
	paddy.add_child(plant)
	_root.add_child(paddy)
	var spot := FROGS.instantiate()
	spot.cover = paddy
	spot.water = 0.17
	_root.add_child(spot)
	assert_true(spot.is_wet(Vector3(3.0, 0.0, 0.0)))
	assert_false(spot.can_vanish(Vector3(3.0, 0.0, 0.0)), "too shallow")
	assert_true(spot.can_vanish(Vector3(0.5, 0.0, 0.0)))
	paddy.hide()
	assert_false(spot.can_vanish(Vector3(0.5, 0.0, 0.0)), "dry season")
