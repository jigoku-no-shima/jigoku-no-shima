extends RefCounted

const MODELS: Dictionary[StringName, Array] = {
	&"cliff_flower": ["res://assets/forest/cliff_flower.glb", 0.24, Vector3.ZERO],
	&"wreck_plank": ["res://assets/beach/boat_plank.glb", 0.62, Vector3(0.0, 90.0, 12.0)],
	&"tree_sap": ["res://assets/3dMesh/tree_sap.glb", 0.165, Vector3.ZERO],
	&"baby_doll": ["res://assets/3dMesh/baby_doll.glb", 0.16, Vector3(0.0, 180.0, 0.0)],
	&"samishi_bone": ["res://assets/3dMesh/samishi_bone.glb", 0.15, Vector3(0.0, 0.0, 70.0)],
	&"smithing_cube": ["res://assets/forest/strange_cube.glb", 0.24, Vector3.ZERO],
}
const PICTURE := 0.24


static func make(item_id: StringName) -> Node3D:
	var holder := Node3D.new()
	if MODELS.has(item_id):
		var setup: Array = MODELS[item_id]
		var model := (load(setup[0]) as PackedScene).instantiate() as Node3D
		holder.add_child(model)
		var box := _box(model)
		model.rotation_degrees = setup[2]
		model.scale = Vector3.ONE * float(setup[1]) / maxf(box.get_longest_axis_size(), 0.001)
		model.position = -(model.basis * box.get_center())
		return holder
	var item := Items.get_item(item_id)
	if item != null and item.icon != null:
		var picture := Sprite3D.new()
		picture.texture = item.icon
		picture.pixel_size = PICTURE / item.icon.get_height()
		picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		picture.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		picture.shaded = true
		holder.add_child(picture)
	return holder


static func _box(model: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var inside := mesh.transform
		var up := mesh.get_parent()
		while up != model:
			inside = (up as Node3D).transform * inside
			up = up.get_parent()
		var part := inside * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box
