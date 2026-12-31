extends CanvasLayer

# Bit above the 20 that cameras and decals use by default
const SEEN := 1 << 24
# Terrain3D draws its ground here for mouse picking
const GROUND := 1 << 31
const SEA := 1 << 25
const COVER := 1 << 26
const MOST_PIECES := 256
const AWAY := Vector3(0.0, 20.0, 24.0)
const REACH := 70.0
const SIZE := 0.45
const BACK := Color(0.012, 0.014, 0.02)
const LINES := Color(1.0, 0.85, 0.2)

var real := false
var _terrain: Node
var _snapped := Vector2.INF
var _marked: Dictionary[int, bool] = {}
var _frame := SubViewportContainer.new()
var _camera := Camera3D.new()
var _cone := MeshInstance3D.new()
var _lines := ImmediateMesh.new()
var _own: Array[VisualInstance3D] = []
var _dark := ShaderMaterial.new()
var _view := SubViewport.new()
var _ground := SubViewport.new()
var _ground_camera := Camera3D.new()


func _ready() -> void:
	layer = 17
	process_priority = 1000
	_frame.stretch = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.anchor_top = 1.0 - SIZE
	add_child(_frame)
	_add_ground()
	_view.handle_input_locally = false
	_frame.add_child(_view)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = BACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color.WHITE
	air.ambient_light_energy = 0.9
	_camera.environment = air
	_camera.cull_mask = SEEN | GROUND
	_view.add_child(_camera)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = LINES
	look.no_depth_test = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.render_priority = 127
	_cone.mesh = _lines
	_cone.material_override = look
	_cone.layers = SEEN
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(_cone)
	_dark.shader = preload("res://dev/debug_menu/bird_view.gdshader")
	_dark.set_shader_parameter(&"back", BACK)
	_dark.set_shader_parameter(&"ground", _ground.get_texture())
	_own = [_cone, _cover(_camera, _dark, SEEN)]
	switch(false)


# Draws how far the ground is, so only ground and sea go black
func _add_ground() -> void:
	_ground.use_hdr_2d = true
	_ground.handle_input_locally = false
	add_child(_ground)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	_ground_camera.environment = air
	_ground.add_child(_ground_camera)
	var look := ShaderMaterial.new()
	look.shader = preload("res://dev/debug_menu/bird_ground.gdshader")
	look.render_priority = 127
	_cover(_ground_camera, look, COVER)


func _cover(camera: Camera3D, look: ShaderMaterial, on_layer: int) -> MeshInstance3D:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	var cover := MeshInstance3D.new()
	cover.mesh = sheet
	cover.material_override = look
	cover.layers = on_layer
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cover.position.z = -1.0
	camera.add_child(cover)
	return cover


func switch(on: bool, map: Node = null) -> void:
	visible = on
	set_process(on)
	_ground.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if map != null:
		_terrain = map.get_node(^"Terrain3D")
		_snapped = Vector2.INF
		for water: VisualInstance3D in map.get_node(^"Sea").find_children("*", "VisualInstance3D", true, false):
			water.layers = water.layers | SEA if on else water.layers & ~SEA
	if not on:
		_mark([])


func _process(_delta: float) -> void:
	var lens := get_viewport().get_camera_3d()
	if lens == null:
		return
	var sides := lens.get_frustum()
	_mark(RenderingServer.instances_cull_convex(sides, lens.get_world_3d().scenario))
	_camera.look_at_from_position(lens.global_position + AWAY, lens.global_position)
	_dark.set_shader_parameter(&"left", Vector4(sides[2].x, sides[2].y, sides[2].z, sides[2].d))
	_dark.set_shader_parameter(&"right", Vector4(sides[4].x, sides[4].y, sides[4].z, sides[4].d))
	_ground.size = _view.size
	_ground_camera.global_transform = _camera.global_transform
	_ground_camera.cull_mask = GROUND | COVER if real else GROUND | COVER | SEA
	# Real mode draws the sea over the black
	_dark.render_priority = -128 if real else 126
	var pieces := _pieces(lens.global_position, sides) if real else PackedVector4Array()
	_dark.set_shader_parameter(&"real", real)
	_dark.set_shader_parameter(&"count", pieces.size())
	pieces.resize(MOST_PIECES)
	_dark.set_shader_parameter(&"pieces", pieces)
	_draw_cone(lens)


# Ground pieces in view, as (left, top, right, bottom). Same layout as terrain_3d_mesher.cpp in Terrain3D 1.1.0
func _pieces(at: Vector3, sides: Array[Plane]) -> PackedVector4Array:
	var found := PackedVector4Array()
	var m: int = _terrain.get(&"mesh_size")
	var levels: int = _terrain.get(&"tessellation_level")
	var spacing: float = _terrain.get(&"vertex_spacing") / pow(2.0, levels)
	var margin: float = _terrain.get(&"cull_margin")
	var heights: Vector2 = _terrain.get(&"data").get_height_range()
	var flat := Vector2(at.x, at.z)
	if not _snapped.is_finite() or maxf(absf(_snapped.x - flat.x), absf(_snapped.y - flat.y)) >= spacing:
		_snapped = flat
	var start := (_snapped / spacing).floor() * spacing
	for level in int(_terrain.get(&"mesh_lods")) + levels:
		var step := pow(2.0, level + 1.0) * spacing
		var middle := (start / step).round() * step
		var next := (start / (step * 2.0)).round() * step * 2.0
		var side := (((middle - next) / step).round() + Vector2.ONE).clamp(Vector2.ZERO, Vector2(2.0, 2.0))
		for piece in _layout(m, level, Vector2i(side)):
			var place := Rect2(middle + piece.position * step * 0.5, piece.size * step * 0.5)
			var box := AABB(Vector3(place.position.x, heights.x - margin, place.position.y), Vector3(place.size.x, heights.y + absf(heights.x) + margin * 2.0, place.size.y))
			if sides.all(func(plane: Plane) -> bool: return plane.distance_to(box.get_support(-plane.normal)) <= 0.0):
				found.append(Vector4(place.position.x, place.position.y, place.end.x, place.end.y))
	return found


func _layout(m: int, level: int, side: Vector2i) -> Array[Rect2]:
	var all: Array[Rect2] = []
	var a := m * 2 + 2
	var b := m * 2 + 4
	var c := m * 2 + 6
	for spots: Array in [[a, a, -b], [b, -b, -c]]:
		all.append(Rect2(spots[side.x], -a - side.y * 2, 2, m * 4 + 8))
		all.append(Rect2(-a, spots[side.y], m * 4 + 4, 2))
	if level == 0:
		for x in range(-2, 2):
			for z in range(-2, 2):
				all.append(Rect2(x * m, z * m, m, m))
		all.append_array([Rect2(m * 2, -m * 2, 2, m * 4 + 2), Rect2(-a, -a, 2, m * 4 + 2), Rect2(-m * 2, -a, m * 4 + 2, 2), Rect2(-a, m * 2, m * 4 + 2, 2)])
		return all
	for spot: Vector2 in [Vector2(2, m + 2), Vector2(m + 2, m + 2), Vector2(m + 2, -2), Vector2(m + 2, -m - 2), Vector2(m + 2, -a), Vector2(-2, -a),
			Vector2(-m - 2, -a), Vector2(-a, -a), Vector2(-a, -m + 2), Vector2(-a, 2), Vector2(-a, m + 2), Vector2(-m + 2, m + 2)]:
		all.append(Rect2(spot, Vector2(m, m)))
	all.append_array([Rect2(m - 2, -a, 4, m), Rect2(-m - 2, m + 2, 4, m), Rect2(m + 2, m - 2, m, 4), Rect2(-a, -m - 2, m, 4)])
	return all


func _mark(ids: PackedInt64Array) -> void:
	var now: Dictionary[int, bool] = {}
	for id in ids:
		now[id] = true
		if not _marked.has(id):
			_set_seen(id, true)
	for id in _marked:
		if not now.has(id):
			_set_seen(id, false)
	_marked = now


func _set_seen(id: int, on: bool) -> void:
	var thing := instance_from_id(id) as VisualInstance3D
	if thing != null and thing not in _own:
		thing.layers = thing.layers | SEEN if on else thing.layers & ~SEEN


func _draw_cone(lens: Camera3D) -> void:
	var size := get_viewport().get_visible_rect().size
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
		corners.append(lens.project_position(corner, REACH))
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 4:
		for point: Vector3 in [lens.global_position, corners[i], corners[i], corners[(i + 1) % 4]]:
			_lines.surface_add_vertex(point)
	_lines.surface_end()
