extends GutTest

const HIDES := preload("res://levels/map/cave_hides.gd")
const MAP := preload("res://levels/map/map.tscn")


class Dark extends Area3D:
	var dark := false

	func is_dark() -> bool:
		return dark


var _root: Node3D
var _player: Node3D
var _dark: Dark
var _village: Node3D
var _cave: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_player = Node3D.new()
	_root.add_child(_player)
	_player.add_to_group(&"player")
	_dark = Dark.new()
	_root.add_child(_dark)
	_village = Node3D.new()
	_root.add_child(_village)
	_cave = Node3D.new()
	_root.add_child(_cave)
	var hides := HIDES.new()
	hides.darkness = _dark
	hides.outside.assign([_village])
	hides.inside.assign([_cave])
	hides.mouths.assign([Vector3.ZERO, Vector3(200, 0, 0)])
	_root.add_child(hides)


func _shown(at: Vector3, dark: bool) -> bool:
	_player.global_position = at
	_dark.dark = dark
	await wait_process_frames(2)
	return _village.visible


func test_the_outside_hides_only_deep_in_the_cave() -> void:
	assert_true(await _shown(Vector3(100, 0, 0), false), "not in the cave")
	assert_true(await _shown(Vector3(20, 0, 0), true), "near the entrance")
	assert_false(await _shown(Vector3(100, 0, 0), true), "deep inside")
	assert_true(await _shown(Vector3(185, 0, 0), true), "near the way out")
	assert_false(await _shown(Vector3(100, 0, 0), true))
	assert_true(await _shown(Vector3(400, 0, 0), false), "travelled away")


func test_the_cave_hides_only_far_outside() -> void:
	await _shown(Vector3(400, 0, 0), false)
	assert_false(_cave.visible, "far outside")
	await _shown(Vector3(290, 0, 0), false)
	assert_true(_cave.visible, "the way out comes into sight")
	await _shown(Vector3(400, 0, 0), true)
	assert_true(_cave.visible, "deep inside")
	await _shown(Vector3(400, 0, 0), false)
	assert_false(_cave.visible)
	var camera := Camera3D.new()
	_root.add_child(camera)
	camera.make_current()
	await wait_process_frames(2)
	assert_true(_cave.visible, "a film looks at the entrance")


func test_the_map_names_both_mouths_and_the_far_places() -> void:
	var map := MAP.instantiate()
	var hides := map.get_node(^"CaveHides")
	assert_eq(hides.darkness, map.get_node(^"Cave/Darkness"))
	assert_eq(hides.outside.size(), 2)
	assert_true(map.get_node(^"Village") in hides.outside)
	assert_true(map.get_node(^"Forest") in hides.outside)
	assert_eq(hides.mouths.size(), 2)
	assert_eq(hides.inside.size(), 24)
	assert_does_not_have(hides.inside, null)
	for seen in ["Floors", "Walls", "Ceilings", "Arches", "Camp", "Glare", "ExitFire"]:
		assert_does_not_have(hides.inside, map.get_node("Cave/" + seen), seen + " shows from the mountain")
	map.free()
