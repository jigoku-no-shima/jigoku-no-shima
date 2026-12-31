extends GutTest

const PLACES: Array[PackedScene] = [
	preload("res://assets/village/yohei_stall.tscn"), preload("res://assets/village/mitsu_stall.tscn"),
	preload("res://assets/village/genzo_stall.tscn"), preload("res://assets/village/house_yohei.tscn"),
	preload("res://assets/village/house_smith.tscn"), preload("res://assets/village/house_l.tscn"),
	preload("res://assets/village/house_l_b.tscn"), preload("res://assets/village/house_long.tscn"),
	preload("res://assets/village/house_long_b.tscn"), preload("res://assets/village/house_fisherman.tscn"),
	preload("res://assets/village/chief_house.tscn"), preload("res://assets/village/chief_gate.tscn"),
	preload("res://assets/village/life/paper_lantern.tscn"),
]


func test_every_lantern_and_herb_bundle_swings_as_one_piece() -> void:
	var found := 0
	for place in PLACES:
		var scene: Node = autofree(place.instantiate())
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if not (part.name.begins_with("lantern") or part.name.begins_with("herb_") or part.name == "paper_lantern"):
				continue
			found += 1
			for surface in part.mesh.get_surface_count():
				var look := part.get_active_material(surface) as ShaderMaterial
				assert_eq(look.get_shader_parameter(&"swing"), 0.34, "%s %s" % [place.resource_path, part.name])
			assert_almost_eq(part.get_aabb().end.y, 0.01, 0.02, "%s %s hangs from its own origin" % [place.resource_path, part.name])
	assert_eq(found, 29)


func test_nothing_solid_on_a_stall_swings_away_from_its_shelf() -> void:
	for i in 4:
		var scene: Node = autofree(PLACES[i].instantiate())
		var body := scene.get_node("Model/" + PLACES[i].resource_path.get_file().get_basename()) as MeshInstance3D
		for surface in body.mesh.get_surface_count():
			var look := body.get_active_material(surface) as ShaderMaterial
			var swing: Variant = look.get_shader_parameter(&"swing")
			assert_true(swing == null or swing == 0.0, "%s %s" % [body.name, look.resource_path])


func test_no_wind_shader_has_a_uniform_named_like_a_value_inside_the_wind() -> void:
	var inside: Array[String] = []
	for found in RegEx.create_from_string("\\b(?:float|vec2|vec3|uint) (\\w+) =").search_all(FileAccess.get_file_as_string("res://assets/wind/wind.gdshaderinc")):
		inside.append(found.get_string(1))
	assert_gt(inside.size(), 5)
	for path in ["res://assets/village/lamp.gdshader", "res://assets/paint/painted.gdshader", "res://assets/paint/painted_cloth.gdshader"]:
		for uniform: Dictionary in (load(path) as Shader).get_shader_uniform_list():
			assert_does_not_have(inside, uniform.name, path)


func test_a_stall_shows_every_good_it_sells_and_nothing_else() -> void:
	for i in 3:
		var goods: Node = autofree(PLACES[i].instantiate()).get_node(^"Goods")
		var sold: Array[StringName] = []
		for entry: StockEntry in goods.stock.sells:
			sold.append(entry.item_id)
			var good := goods.get_node_or_null(NodePath(String(entry.item_id).to_pascal_case()))
			assert_not_null(good, "%s shows %s" % [PLACES[i].resource_path, entry.item_id])
			var item := Items.get_item(entry.item_id)
			if good == null or item.model == null:
				continue
			var shown := _models(good)
			for model in _models(autofree(item.model.instantiate())):
				assert_has(shown, model, "%s looks like the real item" % entry.item_id)
		assert_eq(goods.get_child_count(), sold.size(), PLACES[i].resource_path)


func test_goods_appear_when_the_shop_sells_them() -> void:
	var before := Missions.save_state()
	Missions.load_state({})
	var goods := add_child_autofree(PLACES[0].instantiate()).get_node(^"Goods") as Node3D
	assert_eq(goods.get_children().filter(func(good: Node3D) -> bool: return good.visible).size(), 0, "closed shop, empty stall")
	Missions.load_state({"done": ["lost_kairi"]})
	Missions.changed.emit()
	assert_true((goods.get_node(^"Sword") as Node3D).visible)
	assert_false((goods.get_node(^"FrogHat") as Node3D).visible)
	Missions.load_state(before)


func test_signpost_turns_slanted_arrows() -> void:
	var post: Node3D = (load("res://assets/route/signpost.tscn") as PackedScene).instantiate()
	post.set(&"text", "↖ Here\n↗ There")
	add_child_autofree(post)
	var label := post.get_node(^"Text") as Label3D
	assert_eq(label.get_child_count(), 2)
	assert_almost_eq((label.get_child(0) as Node3D).rotation_degrees.z, 45.0, 0.1)
	assert_almost_eq((label.get_child(1) as Node3D).rotation_degrees.z, -45.0, 0.1)
	assert_false("↗" in label.text)


func _models(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in [root] + root.find_children("*", "", true, false):
		if node.scene_file_path.ends_with(".glb"):
			found.append(node.scene_file_path)
	return found


func test_yoheis_closed_sign_hangs_until_he_sells_again() -> void:
	var before := Missions.save_state()
	var yohei: NPC = autofree(preload("res://characters/npcs/yohei.tscn").instantiate())
	Missions.load_state({"active": ["lost_kairi"], "done": ["seek_the_elder"]})
	var stall: Node3D = add_child_autofree(PLACES[0].instantiate())
	var closed := stall.get_node(^"ClosedSign") as Node3D
	assert_true(closed.visible)
	assert_true(yohei.is_shop_closed())
	Missions.load_state({"active": ["field_work"], "done": ["seek_the_elder", "lost_kairi"]})
	assert_false(closed.visible, "gone when the shop sells")
	assert_false(yohei.is_shop_closed())
	Missions.load_state({"active": ["lost_kairi"], "done": ["seek_the_elder"]})
	assert_true(closed.visible, "back when an earlier save loads")
	Missions.load_state({"done": ["seek_the_elder", "lost_kairi"]})
	assert_false(((add_child_autofree(PLACES[0].instantiate()) as Node3D).get_node(^"ClosedSign") as Node3D).visible, "never there in a later save")
	Missions.load_state(before)
