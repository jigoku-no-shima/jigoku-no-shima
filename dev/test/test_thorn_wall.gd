extends GutTest

const THORN_WALL := preload("res://levels/map/thorn_wall.gd")
const BRUSHES: Array[PackedScene] = [preload("res://assets/forest/thorn_brush_a.tscn"), preload("res://assets/forest/thorn_brush_b.tscn"), preload("res://assets/forest/thorn_brush_c.tscn")]
const Fixtures := preload("res://dev/test/fixtures.gd")

var _wall: Node3D
var _missions: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()


func before_each() -> void:
	Engine.time_scale = 4.0
	Missions.load_state({"active": ["sticky_situation"], "steps": {"sticky_situation": 1}})
	_wall = Node3D.new()
	_wall.set_script(THORN_WALL)
	_wall.set("removed_by_mission", &"sticky_situation")
	for i in BRUSHES.size():
		var brush := BRUSHES[i].instantiate() as Node3D
		brush.position = Vector3(i * 4.0 - 4.0, 0.2 * i, 0.0)
		_wall.add_child(brush)
	var shot := Marker3D.new()
	shot.name = "Shot"
	shot.position = Vector3(0.0, 2.0, 7.0)
	_wall.add_child(shot)
	add_child(_wall)
	await wait_physics_frames(2)


func after_each() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(_wall):
		_wall.free()
	Dialogue.hide_dialogue()
	get_tree().paused = false


func after_all() -> void:
	Missions.load_state(_missions)


func _woven() -> MeshInstance3D:
	for child in _wall.get_children():
		if child is MeshInstance3D and child.mesh is ArrayMesh:
			return child
	return null


func _peel() -> float:
	return (_woven().mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"peel")


func _brushes() -> Array:
	return _wall.get_children().filter(func(child: Node) -> bool: return child is StaticBody3D)


func _woven_box() -> AABB:
	var points: PackedVector3Array = _woven().mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


func test_the_vines_take_the_place_of_the_models() -> void:
	var box := AABB()
	var corners := 0
	for brush: Node in _brushes():
		for model: MeshInstance3D in brush.find_children("*", "MeshInstance3D", true, false):
			var part := model.global_transform * model.get_aabb()
			box = part if corners == 0 else box.merge(part)
			for surface in model.mesh.get_surface_count():
				corners += model.mesh.surface_get_array_index_len(surface)
	Missions.defeated(&"cedar")
	assert_not_null(_woven())
	assert_gt(corners, 0)
	assert_eq(_woven().mesh.surface_get_array_index_len(0), corners, "every triangle is kept")
	var woven := _woven_box()
	assert_almost_eq(woven.position, box.position, Vector3.ONE * 0.01, "same place")
	assert_almost_eq(woven.size, box.size, Vector3.ONE * 0.01, "same size")
	for brush: Node in _brushes():
		for model: MeshInstance3D in brush.find_children("*", "MeshInstance3D", true, false):
			assert_false(model.visible, "model hidden")


func test_every_vine_is_pulled_underground_away_from_the_middle() -> void:
	Missions.defeated(&"cedar")
	var arrays := _woven().mesh.surface_get_arrays(0)
	var roots: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var timing: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var highest := -INF
	var latest := 0.0
	var closest := INF
	for i in timing.size():
		highest = maxf(highest, roots[i * 4 + 1])
		latest = maxf(latest, timing[i].x)
		if arrays[Mesh.ARRAY_COLOR][i].a > 0.5:
			closest = minf(closest, absf(roots[i * 4]))
		else:
			assert_almost_eq(roots[i * 4 + 1], -0.8, 0.01, "the core ends underground")
	assert_lt(highest, -0.2, "roots end below the ground")
	assert_lt(latest, 0.56, "every vine is in before the peel ends")
	assert_gt(closest, 0.5, "no vine is left in the middle")


func test_the_way_opens_only_once_the_vines_are_in() -> void:
	Missions.defeated(&"cedar")
	var body := _brushes()[0] as StaticBody3D
	var early := [false]
	var open := func() -> bool:
		if body.collision_layer != 0:
			return false
		early[0] = _peel() < 0.98
		return true
	assert_ne(body.collision_layer, 0, "still shut as the scene starts")
	assert_true(await Fixtures.wait_for(get_tree(), open, 6.0), "opens")
	assert_false(early[0], "not before the vines are in")
	for brush: StaticBody3D in _brushes():
		assert_eq(brush.collision_layer | brush.collision_mask, 0)
	var gone: WeakRef = weakref(_wall)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return gone.get_ref() == null, 6.0), "wall removed")
