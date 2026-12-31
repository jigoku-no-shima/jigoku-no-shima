extends GutTest

const CAVE_UNSEAL := preload("res://levels/map/cave_unseal.gd")
const ROPE_SEAL := preload("res://assets/cave/rope_seal.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")

var _root: Node3D
var _seal: StaticBody3D
var _unseal: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_seal = ROPE_SEAL.instantiate()
	_seal.position = Vector3(3, 0, -5)
	_root.add_child(_seal)
	var boss: ArenaBoss = MEZU.instantiate()
	boss.position = Vector3(0, 0, 40)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(boss)
	_unseal = Node3D.new()
	_unseal.set_script(CAVE_UNSEAL)
	_unseal.position = _seal.position
	var shot := Marker3D.new()
	shot.name = &"Shot"
	_unseal.add_child(shot)
	var flare := OmniLight3D.new()
	flare.name = &"Flare"
	_unseal.add_child(flare)
	_unseal.set(&"seal", _seal)
	_unseal.set(&"boss", boss)
	_root.add_child(_unseal)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_every_rope_is_told_apart() -> void:
	_unseal._burn()
	var ropes := _seal.find_child("ropes", true, false) as MeshInstance3D
	var found := {}
	for surface in ropes.mesh.get_surface_count():
		var arrays := ropes.mesh.surface_get_arrays(surface)
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			var kind := int(arrays[Mesh.ARRAY_TEX_UV][i].x)
			found[kind] = true
			if absf(at.x) > 4.0:
				assert_eq(kind, 0 if at.y > 3.0 else (1 if at.y > 0.85 else 2), "rope end at %s" % at)
			if at.y > 1.3 and at.y < 3.7:
				assert_eq(kind, 3, "crossing rope at %s" % at)
	assert_eq(found.size(), 4)


func test_fire_reaches_every_charm_before_the_top_rope_snaps() -> void:
	_unseal._burn()
	assert_eq(_unseal._charms.size(), 30)
	for charm: Dictionary in _unseal._charms:
		var done: float = _unseal.wake_seconds + charm["fuse"] / _unseal.fire_speed + _unseal.charm_seconds
		assert_lt(done, _unseal.snap_seconds.x + 0.2, String(charm["node"].name))


func test_scene_length_and_cleanup() -> void:
	Engine.time_scale = 4.0
	var seconds: float = _unseal._burn()
	assert_between(seconds, 5.0, 6.0)
	assert_eq(_seal.collision_layer, 0)
	var seal: WeakRef = weakref(_seal)
	var unseal: WeakRef = weakref(_unseal)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return seal.get_ref() == null, 6.0), "seal gone")
	assert_true(is_instance_valid(unseal.get_ref()), "embers outlive it")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return unseal.get_ref() == null, 6.0), "effect gone")


func _wall(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_root.add_child(body)


func test_snapped_ropes_stay_out_of_the_arch_and_the_ground() -> void:
	var fall_script := preload("res://levels/map/seal_fall.gd")
	_seal.collision_layer = 0
	_wall(Vector3(30, 1, 30), _seal.position + Vector3(0, -0.5, 0))
	for way: float in [-1.0, 1.0]:
		_wall(Vector3(2, 8, 2), _seal.position + Vector3(way * 5.2, 4, 0))
	await wait_physics_frames(3)
	var fall := fall_script.new(_seal.global_transform, _root.get_world_3d().direct_space_state, [] as Array[RID])
	for rope in 3:
		fall.snap(rope, 0.2)
	for i in 240:
		fall.tick(1.0 / 60.0, Vector3.ZERO)
	for i in fall.spots.size():
		if i % fall_script.NODES < fall_script.FIXED:
			continue
		assert_gt(fall.spots[i].y, 0.04, "above the ground, %d" % i)
		assert_lt(absf(fall.spots[i].x), 4.18, "beside the pillar, %d" % i)
	assert_lt(fall.spots[13].y, 0.6, "the end of the top rope hangs down")
