extends GutTest

const LOOKS := "res://assets/wind/"
const MODELS := ["forest", "beach", "village", "pass"]
const BLOWN: Array[String] = ["plant.gdshader", "plant_two_sided.gdshader", "cloth.gdshader", "painted.gdshader", "painted_plant.gdshader", "pinwheel.gdshader", "candle_flame.gdshader", "leaves.gdshader", "bark.gdshader", "crop.gdshader"]


func test_imported_models_use_their_wind_looks() -> void:
	var found := 0
	for folder: String in MODELS:
		for file in DirAccess.get_files_at("res://assets/" + folder):
			if not file.ends_with(".glb.import"):
				continue
			var model := "res://assets/%s/%s" % [folder, file.trim_suffix(".import")]
			var settings := ConfigFile.new()
			settings.load(model + ".import")
			var parts: Dictionary = settings.get_value("params", "_subresources", {}).get("materials", {})
			var wanted := {}
			for part: String in parts:
				var path: String = parts[part].get("use_external/fallback_path", "")
				if path.begins_with(LOOKS):
					wanted[path] = true
			if wanted.is_empty():
				continue
			var scene: Node = load(model).instantiate()
			for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				for surface in mesh.mesh.get_surface_count():
					var look := mesh.mesh.surface_get_material(surface) as ShaderMaterial
					if look != null and look.resource_path.begins_with(LOOKS):
						assert_true(look.shader.resource_path.get_file() in BLOWN, look.resource_path)
						wanted.erase(look.resource_path)
			scene.free()
			assert_eq(wanted.keys(), [], model)
			found += 1
	assert_gt(found, 20)


func test_rope_stone_frees_without_errors() -> void:
	var stone: Node3D = load("res://assets/pass/rope_stone_b.tscn").instantiate()
	add_child(stone)
	var ropes := stone.get_node("Ropes").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_eq((ropes.get_active_material(0) as ShaderMaterial).shader.resource_path.get_file(), "painted.gdshader")
	stone.free()
	var plain: Node = load("res://assets/pass/rope_stone_b.glb").instantiate()
	var mesh := plain.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_eq(mesh.mesh.get_surface_count(), 6, "the barrier cuts rope and paper out of this model")
	assert_true(mesh.mesh.surface_get_material(0) is BaseMaterial3D, "the barrier rebuilds the plain model")
	plain.free()
	await get_tree().process_frame
	assert_engine_error_count(0)


func test_pass_air_uses_the_shared_wind() -> void:
	var map: Node3D = load("res://levels/map/map.tscn").instantiate()
	for part: String in ["Dust", "Grit"]:
		var air := map.get_node("Pass/Mood/" + part) as GPUParticles3D
		assert_true((air.process_material as ShaderMaterial).shader.code.contains("wind.gdshaderinc"), part)
	map.free()
