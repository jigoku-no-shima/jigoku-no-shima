extends GutTest

const HIDES := preload("res://levels/map/arena_hides.gd")
const MAP := preload("res://levels/map/map.tscn")


class Ring extends ArenaBarrier:
	func _ready() -> void:
		set_physics_process(false)
		set_process(false)


var _root: Node3D
var _ring: Ring
var _camera: Camera3D
var _house: Node3D
var _gone: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_ring = Ring.new()
	_root.add_child(_ring)
	_camera = Camera3D.new()
	_root.add_child(_camera)
	_camera.current = true
	_house = Node3D.new()
	_root.add_child(_house)
	_gone = Node3D.new()
	_gone.visible = false
	_root.add_child(_gone)
	var hides: Node = HIDES.new()
	hides.barrier = _ring
	hides.unseen.assign([_house, _gone])
	_root.add_child(hides)


func _shown(up: bool, away: float) -> bool:
	_ring._up = up
	_camera.global_position = Vector3(away, 2, 0)
	await wait_process_frames(2)
	return _house.visible


func test_hides_only_with_the_camera_in_a_closed_ring() -> void:
	assert_true(await _shown(false, 0.0), "ring down")
	assert_false(await _shown(true, 0.0), "ring up")
	assert_true(await _shown(true, 40.0), "camera outside")
	assert_false(await _shown(true, 10.0), "back inside")
	assert_true(await _shown(false, 10.0), "ring down again")


func test_shows_all_when_the_ring_is_gone_and_keeps_what_was_hidden() -> void:
	assert_false(await _shown(true, 0.0), "ring up")
	_ring.free()
	await wait_process_frames(2)
	assert_true(_house.visible, "shown after the boss is gone")
	assert_false(_gone.visible, "hidden by something else, stays hidden")


func test_shows_all_while_a_scene_pauses_the_game() -> void:
	assert_false(await _shown(true, 0.0), "ring up")
	get_tree().paused = true
	_ring._up = false
	for i in 2:
		await get_tree().process_frame
	get_tree().paused = false
	assert_true(_house.visible, "ring falls in the last scene of the boss")


func test_the_map_names_real_places() -> void:
	var map := MAP.instantiate()
	var found := 0
	for hides in map.find_children("*Hides", "Node", true, false):
		if hides.get_script() != HIDES:
			continue
		found += 1
		assert_not_null(hides.barrier, "%s has a ring" % hides.name)
		assert_gt(hides.unseen.size(), 5, "%s has places" % hides.name)
		for part: Node3D in hides.unseen:
			assert_not_null(part, "%s: a place is missing" % hides.name)
			assert_false(part.is_ancestor_of(hides.barrier), "%s would hide the fight" % part.name)
	assert_gt(found, 0)
	map.free()
