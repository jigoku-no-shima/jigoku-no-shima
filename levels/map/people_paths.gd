@tool
extends "res://levels/map/enemy_paths.gd"

const GROUP := &"people_paths"
const MERGE := 0.25

@export var vanishing: Array[Node3D] = []
@export var home: Node3D

var _own_map: RID


func _ready() -> void:
	_own_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(_own_map, true)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(_own_map, MERGE)
	set_navigation_map(_own_map)
	add_to_group(GROUP)
	super._ready()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _own_map.is_valid():
		NavigationServer3D.free_rid(_own_map)


func rebuild() -> void:
	var layers := _clear_the_way()
	super.rebuild()
	for body in layers:
		body.collision_layer = layers[body]
	update_configuration_warnings()


func fingerprint() -> String:
	var layers := _clear_the_way()
	var print_of_map := super.fingerprint()
	for body in layers:
		body.collision_layer = layers[body]
	return print_of_map


func _clear_the_way() -> Dictionary[CollisionObject3D, int]:
	var layers: Dictionary[CollisionObject3D, int] = {}
	for thing in vanishing:
		for node: Node in [thing] + thing.find_children("*", "StaticBody3D", true, false):
			var body := node as CollisionObject3D
			if body != null and body.collision_layer != 0:
				layers[body] = body.collision_layer
				body.collision_layer = 0
	return layers


func _safe_boxes() -> Array[CollisionShape3D]:
	return []


func _homes() -> PackedVector3Array:
	return PackedVector3Array([home.global_position])


func _drop_far_ground(mesh: NavigationMesh) -> void:
	var points := mesh.get_vertices()
	var crowded := _crowded(mesh, points)
	var cell := _merge_cell(mesh)
	var touching := {}
	var start := 0
	var nearest := INF
	for i in mesh.get_polygon_count():
		if crowded.has(i):
			continue
		var middle := Vector3.ZERO
		var polygon := mesh.get_polygon(i)
		for corner in polygon.size():
			middle += points[polygon[corner]] / polygon.size()
			touching.get_or_add(_edge(polygon, corner, points, cell), []).append(i)
		if middle.distance_squared_to(home.global_position) < nearest:
			nearest = middle.distance_squared_to(home.global_position)
			start = i
	var reached := {start: true}
	var open: Array[int] = [start]
	while not open.is_empty():
		var polygon := mesh.get_polygon(open.pop_back())
		for corner in polygon.size():
			for other: int in touching[_edge(polygon, corner, points, cell)]:
				if not reached.has(other):
					reached[other] = true
					open.append(other)
	var kept_points := PackedVector3Array()
	var moved := {}
	var kept: Array[PackedInt32Array] = []
	for i: int in reached:
		var polygon := mesh.get_polygon(i)
		for corner in polygon.size():
			var old := polygon[corner]
			if not moved.has(old):
				moved[old] = kept_points.size()
				kept_points.append(points[old])
			polygon[corner] = moved[old]
		kept.append(polygon)
	mesh.clear()
	mesh.vertices = kept_points
	for polygon in kept:
		mesh.add_polygon(polygon)


func _crowded(mesh: NavigationMesh, points: PackedVector3Array) -> Dictionary[int, bool]:
	var cell := _merge_cell(mesh)
	var sharing := {}
	var out: Dictionary[int, bool] = {}
	for i in mesh.get_polygon_count():
		var polygon := mesh.get_polygon(i)
		for corner in polygon.size():
			var ends := _edge(polygon, corner, points, cell)
			if ends[0] == ends[1]:
				out[i] = true
			sharing.get_or_add(ends, []).append(i)
	for ends: Array in sharing:
		var those: Array = sharing[ends].filter(func(i: int) -> bool: return not out.has(i))
		those.sort_custom(func(a: int, b: int) -> bool: return _size_of(mesh, points, a) > _size_of(mesh, points, b))
		for i: int in those.slice(2):
			out[i] = true
	return out


func _merge_cell(mesh: NavigationMesh) -> Vector3:
	return Vector3(mesh.cell_size, mesh.cell_height, mesh.cell_size) * MERGE


func _edge(polygon: PackedInt32Array, corner: int, points: PackedVector3Array, cell: Vector3) -> Array[Vector3i]:
	var ends: Array[Vector3i] = [Vector3i((points[polygon[corner]] / cell).floor()), Vector3i((points[polygon[(corner + 1) % polygon.size()]] / cell).floor())]
	ends.sort()
	return ends


func _size_of(mesh: NavigationMesh, points: PackedVector3Array, index: int) -> float:
	var polygon := mesh.get_polygon(index)
	var area := 0.0
	for i in range(2, polygon.size()):
		area += (points[polygon[i - 1]] - points[polygon[0]]).cross(points[polygon[i]] - points[polygon[0]]).length()
	return area
