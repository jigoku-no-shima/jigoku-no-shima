extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const SOLE := 0.043

var _player: Player


func _stand(scene: String, at: Vector3) -> void:
	var place: Node3D = (load(scene) as PackedScene).instantiate()
	add_child_autofree(place)
	_player = PLAYER.instantiate()
	_player.position = at
	add_child_autofree(_player)
	await wait_seconds(0.8)


func _sole(foot: String) -> float:
	return (_player.get_node("Armature/Skeleton3D/" + foot) as Node3D).global_position.y - SOLE


func test_feet_stand_on_the_shrine_step_that_is_seen() -> void:
	await _stand("res://assets/village/village_shrine.tscn", Vector3(0.0, 0.75, 1.16))
	assert_true(_player.is_on_floor())
	assert_gt(_player.global_position.y, 0.5, "the ramp carries him higher than the step")
	for foot: String in ["LeftFoot", "RightFoot"]:
		assert_almost_eq(_sole(foot), 0.45, 0.03, foot)


func test_feet_on_a_flat_floor_are_left_alone() -> void:
	await _stand("res://assets/village/forge.tscn", Vector3(0.6, 0.4, 0.3))
	for foot: String in ["LeftFoot", "RightFoot"]:
		assert_almost_eq(_sole(foot), _player.global_position.y, 0.03, foot)


func test_every_ramp_that_is_marked_has_treads() -> void:
	for scene: String in ["village/village_shrine", "village/chief_house", "village/house_farmer", "village/house_fisherman", "village/house_l", "village/house_l_b", "village/house_long", "village/house_long_b", "village/house_smith", "village/house_yohei", "pass/watchtower", "summit/arena"]:
		var place: Node3D = (load("res://assets/%s.tscn" % scene) as PackedScene).instantiate()
		var treads := place.get_node_or_null(^"Treads") as StaticBody3D
		assert_not_null(treads, scene)
		assert_eq(treads.collision_layer, StairGround.TREADS, scene)
		assert_true(place.get_children().any(func(child: Node) -> bool: return child.is_in_group(StairGround.STAIRS)), scene)
		place.free()


func test_short_taps_never_jerk_the_body() -> void:
	await _stand("res://assets/village/village_shrine.tscn", Vector3(0.0, 0.85, 1.0))
	var body := _player.get_node("Armature/Skeleton3D/Body") as Node3D
	var fastest := 0.0
	for tap in 5:
		var last := body.global_position.y
		Input.action_press(&"back" if tap % 2 == 0 else &"forward")
		for i in 24:
			if i == 3:
				Input.action_release(&"back")
				Input.action_release(&"forward")
			await get_tree().physics_frame
			await get_tree().process_frame
			fastest = maxf(fastest, absf(body.global_position.y - last) * Engine.physics_ticks_per_second)
			last = body.global_position.y
	assert_true(_player.is_on_floor())
	assert_lt(fastest, 3.0, "the body drops and pops back between two steps")


func test_the_tower_misses_no_step() -> void:
	var tower: Node3D = (load("res://assets/pass/watchtower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	var tops: Array[float] = []
	for tread: CollisionShape3D in tower.get_node(^"Treads").get_children():
		tops.append(tread.position.y + (tread.shape as BoxShape3D).size.y * 0.5)
	tops.sort()
	for i in range(1, tops.size()):
		assert_lt(tops[i] - tops[i - 1], 0.3, "gap above %.2f" % tops[i - 1])
	assert_true(tower.get_node(^"Rails").is_in_group(Player.CAMERA_IGNORE))
	for spare: String in ["LooseTread1", "LooseTread2"]:
		assert_not_null((tower.get_node(spare) as MeshInstance3D).mesh, spare)
