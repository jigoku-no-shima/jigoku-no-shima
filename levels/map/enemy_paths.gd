@tool
extends NavigationRegion3D

const AREA := AABB(Vector3(0.0, -2.0, 0.0), Vector3(512.0, 160.0, 512.0))
const SEA_FLOOR := 0.0
const ENEMY_REACH := 36.0
const BUILT_FROM := &"built_from"
const SafeZone := preload("res://characters/enemies/safe_zone.gd")

@export var terrain: Terrain3D
@export var enemies: Node3D
@export_tool_button("Rebuild Enemy Paths", "NavigationMesh") var rebuild_button: Callable = rebuild

func _ready() -> void:
	if navigation_mesh != null:
		NavigationServer3D.map_set_cell_size(get_navigation_map(), navigation_mesh.cell_size)
		NavigationServer3D.map_set_cell_height(get_navigation_map(), navigation_mesh.cell_height)

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		update_configuration_warnings()

func _get_configuration_warnings() -> PackedStringArray:
	if is_stale():
		return ["The map changed since these paths were built. Press Rebuild Enemy Paths, then save."]
	return []

func is_stale() -> bool:
	return navigation_mesh == null or navigation_mesh.get_meta(BUILT_FROM, "") != fingerprint()

func rebuild() -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source, owner)
	source.add_faces(_land(), Transform3D.IDENTITY)
	for box in _safe_boxes():
		_block(source, box)
	var built := navigation_mesh
	built.filter_baking_aabb = AREA
	built.set_meta(BUILT_FROM, fingerprint())
	navigation_mesh = null
	NavigationServer3D.bake_from_source_geometry_data(built, source)
	_drop_far_ground(built)
	navigation_mesh = built
	if not built.resource_path.is_empty():
		var error := ResourceSaver.save(built, built.resource_path, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("EnemyPaths: could not save %s (%s)" % [built.resource_path, error_string(error)])
	update_configuration_warnings()
	print("Enemy paths rebuilt: %d pieces" % built.get_polygon_count())

func fingerprint() -> String:
	var lines := PackedStringArray()
	for node in owner.find_children("*", "StaticBody3D", true, false):
		var body := node as StaticBody3D
		if not body.collision_layer & navigation_mesh.geometry_collision_mask:
			continue
		for child in body.get_children():
			var shape := child as CollisionShape3D
			if shape != null and not shape.disabled and shape.shape != null:
				lines.append(_describe(shape))
	for box in _safe_boxes():
		lines.append(_describe(box))
	for home in _homes():
		lines.append(str(Vector3i(home.round())))
	lines.sort()
	for location: Vector2i in terrain.data.get_region_locations():
		var region: Terrain3DRegion = terrain.data.get_region(location)
		lines.append("%s %d %d" % [location, hash(region.height_map.get_data()), hash(region.control_map.get_data())])
	return "\n".join(lines).md5_text()

func _describe(piece: CollisionShape3D) -> String:
	var place := piece.global_transform
	var numbers := PackedInt32Array()
	for axis: Vector3 in [place.basis.x, place.basis.y, place.basis.z, place.origin]:
		for i in 3:
			numbers.append(roundi(axis[i] * 100.0))
	for property in piece.shape.get_property_list():
		if property["usage"] & PROPERTY_USAGE_STORAGE and property["type"] in [TYPE_FLOAT, TYPE_VECTOR3]:
			var value: Variant = piece.shape.get(property["name"])
			var size: Vector3 = value if value is Vector3 else Vector3(value, 0.0, 0.0)
			for i in 3:
				numbers.append(roundi(size[i] * 100.0))
	if piece.shape is ConcavePolygonShape3D:
		numbers.append(hash(piece.shape.get_faces()))
	return piece.shape.get_class() + str(numbers)

func _land() -> PackedVector3Array:
	var faces := terrain.generate_nav_mesh_source_geometry(AREA, false)
	var land := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if maxf(faces[i].y, maxf(faces[i + 1].y, faces[i + 2].y)) > SEA_FLOOR:
			land.append(faces[i])
			land.append(faces[i + 1])
			land.append(faces[i + 2])
	return land

func _homes() -> PackedVector3Array:
	var homes := PackedVector3Array()
	for kind in enemies.get_children():
		for enemy: Node3D in kind.get_children():
			homes.append(enemy.global_position)
	return homes

func _drop_far_ground(mesh: NavigationMesh) -> void:
	var homes := _homes()
	var old_points := mesh.get_vertices()
	var points := PackedVector3Array()
	var moved := {}
	var kept: Array[PackedInt32Array] = []
	for i in mesh.get_polygon_count():
		var polygon := mesh.get_polygon(i)
		if not _is_near(old_points[polygon[0]], homes):
			continue
		for corner in polygon.size():
			var old := polygon[corner]
			if not moved.has(old):
				moved[old] = points.size()
				points.append(old_points[old])
			polygon[corner] = moved[old]
		kept.append(polygon)
	mesh.clear()
	mesh.vertices = points
	for polygon in kept:
		mesh.add_polygon(polygon)

func _is_near(point: Vector3, homes: PackedVector3Array) -> bool:
	for home in homes:
		if point.distance_squared_to(home) < ENEMY_REACH * ENEMY_REACH:
			return true
	return false

func _safe_boxes() -> Array[CollisionShape3D]:
	var boxes: Array[CollisionShape3D] = []
	for node in owner.find_children("*", "Area3D", true, false):
		if node.get_script() == SafeZone:
			for child in node.get_children():
				if child is CollisionShape3D and child.shape is BoxShape3D:
					boxes.append(child)
	return boxes

func _block(source: NavigationMeshSourceGeometryData3D, piece: CollisionShape3D) -> void:
	var half := (piece.shape as BoxShape3D).size * 0.5
	var place := piece.global_transform
	var corners := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		corners.append(place * Vector3(corner.x * half.x, 0.0, corner.y * half.z))
	source.add_projected_obstruction(corners, place.origin.y - half.y, half.y * 2.0, false)
