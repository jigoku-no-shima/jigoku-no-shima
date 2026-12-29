extends RefCounted

const LANTERN := preload("res://assets/village/life/paper_lantern.tscn")
const RAFT := preload("res://assets/village/life/lantern_raft.glb")
const SIZE := 0.5
const CHILD := &"kairi"
const CHILD_SIZE := 0.38
const HANG := 0.518
const RIBS_ONLY := 0.001
const GLOWS := 0.62
const THIN_HANDS: Dictionary[StringName, float] = {&"genzo": 0.022}
const GLOW := Color(1.0, 0.64, 0.3)


static func size_for(who: StringName) -> float:
	return CHILD_SIZE if who == CHILD else SIZE


static func looks() -> Array[ShaderMaterial]:
	var made: Array[ShaderMaterial] = []
	var village := LANTERN.instantiate()
	for surface in 3:
		var look: ShaderMaterial = (village.get_node(^"Model/paper_lantern") as MeshInstance3D).get_surface_override_material(surface).duplicate()
		look.set_shader_parameter(&"swing", 0.0)
		look.set_shader_parameter(&"face", RIBS_ONLY)
		made.append(look)
	village.free()
	made[-1].set_shader_parameter(&"lit", 1.0)
	made[-1].set_shader_parameter(&"glow", GLOW)
	made[-1].set_shader_parameter(&"strength", GLOWS)
	return made


static func make(size: float, paints: Array[ShaderMaterial]) -> Node3D:
	var root := Node3D.new()
	var paper := LANTERN.instantiate()
	paper.scale = Vector3.ONE * size
	paper.position.y = HANG * size + 0.01
	root.add_child(paper)
	var mesh := paper.get_node(^"Model/paper_lantern") as MeshInstance3D
	for surface in paints.size():
		mesh.set_surface_override_material(surface, paints[surface])
	mesh.visibility_range_end = 0.0
	var raft := RAFT.instantiate()
	raft.scale = Vector3.ONE * size
	(raft.get_node(^"lantern_raft") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(raft)
	return root
