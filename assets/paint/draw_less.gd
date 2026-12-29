@tool
extends EditorScenePostImport

## Joins the surfaces of the model's main mesh into one shadow, so the sun draws it once and not once per material.
## Surfaces that move in the wind keep a shadow of their own.
## Small parts fade out where they are only about 5 pixels tall. Lanterns stay, their light is seen from afar

const SIGHT := 154.0
const LONGEST := 130.0
const FADE := 0.12


func _post_import(scene: Node) -> Object:
	var body := get_source_file().get_file().get_basename()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_fade_far(part)
		if part.skin != null or not String(part.name).begins_with(body):
			continue
		var still: Array[int] = []
		var moving: Array[int] = []
		for surface in part.mesh.get_surface_count():
			(moving if _moves(part.mesh.surface_get_material(surface)) else still).append(surface)
		if still.size() < 2:
			continue
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(scene, part, "Shadow", _join(part.mesh, still))
		if not moving.is_empty():
			_add(scene, part, "MovingShadow", _pick(part.mesh, moving))
	return scene


func _fade_far(part: MeshInstance3D) -> void:
	var reach := part.mesh.get_aabb().get_longest_axis_size() * SIGHT
	if part.skin != null or reach > LONGEST or String(part.name).begins_with("lantern"):
		return
	part.visibility_range_end = reach
	part.visibility_range_end_margin = reach * FADE
	part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _add(scene: Node, part: MeshInstance3D, title: String, mesh: ArrayMesh) -> void:
	var shadow := MeshInstance3D.new()
	shadow.name = title
	shadow.mesh = mesh
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visibility_range_end = part.visibility_range_end
	shadow.visibility_range_end_margin = part.visibility_range_end_margin
	part.add_child(shadow)
	shadow.owner = scene


func _moves(look: Material) -> bool:
	if look is BaseMaterial3D:
		return (look as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var painted := look as ShaderMaterial
	if painted == null:
		return false
	var code := painted.shader.code
	if code.contains("uniform float swing"):
		var swing: Variant = painted.get_shader_parameter(&"swing")
		return swing != null and swing > 0.0
	return RegEx.create_from_string("VERTEX(\\.\\w+)?\\s*[-+*/]?=[^=]|discard|ALPHA").search(code) != null


func _pick(mesh: Mesh, surfaces: Array[int]) -> ArrayMesh:
	var picked := ArrayMesh.new()
	for surface in surfaces:
		var tool := SurfaceTool.new()
		tool.create_from(mesh, surface)
		tool.set_material(mesh.surface_get_material(surface))
		tool.commit(picked)
	return picked


func _is_two_sided(mesh: Mesh, surfaces: Array[int]) -> bool:
	for surface in surfaces:
		var look := mesh.surface_get_material(surface)
		if look is ShaderMaterial and (look as ShaderMaterial).shader.code.contains("cull_disabled"):
			return true
		if look is BaseMaterial3D and (look as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
			return true
	return false


func _join(mesh: Mesh, surfaces: Array[int]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for surface in surfaces:
		var arrays := mesh.surface_get_arrays(surface)
		var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal(normals[i])
			tool.add_vertex(spots[i])
	tool.index()
	var look := StandardMaterial3D.new()
	if _is_two_sided(mesh, surfaces):
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var joined := ImporterMesh.new()
	joined.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, look)
	joined.generate_lods(25.0, 60.0, [])
	return joined.get_mesh()
