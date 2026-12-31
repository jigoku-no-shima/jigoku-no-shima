extends GutTest

const HOUSE := preload("res://assets/village/house_long.tscn")
const LAUNDRY := preload("res://assets/village/laundry_line.tscn")
const CHEST := preload("res://assets/route/chest.tscn")


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


func test_a_house_has_one_shadow_of_the_same_shape() -> void:
	var house: Node = autofree(HOUSE.instantiate())
	var body := house.get_node(^"Model/house_long") as MeshInstance3D
	var shadow := body.get_node(^"Shadow") as MeshInstance3D
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(shadow.mesh.get_surface_count(), 1)
	assert_eq(_triangles(shadow.mesh), _triangles(body.mesh))
	assert_true(shadow.mesh.get_aabb().is_equal_approx(body.mesh.get_aabb()))


func test_cloth_in_the_wind_keeps_a_moving_shadow() -> void:
	var line: Node = autofree(LAUNDRY.instantiate())
	var body := line.get_node(^"Model/laundry_line") as MeshInstance3D
	var shadow := body.get_node(^"Shadow") as MeshInstance3D
	var moving := body.get_node(^"MovingShadow") as MeshInstance3D
	assert_eq(_triangles(shadow.mesh) + _triangles(moving.mesh), _triangles(body.mesh))
	assert_eq((moving.mesh.surface_get_material(0) as ShaderMaterial).shader.resource_path.get_file(), "cloth.gdshader")


func test_small_parts_fade_far_away_and_lanterns_do_not() -> void:
	var chest: Node = autofree(CHEST.instantiate())
	var base := chest.get_node(^"Model/chest_base") as MeshInstance3D
	assert_between(base.visibility_range_end, 90.0, 110.0)
	assert_eq(base.visibility_range_fade_mode, GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
	var house: Node = autofree(HOUSE.instantiate())
	assert_eq((house.get_node(^"Model/lantern_1") as MeshInstance3D).visibility_range_end, 0.0)
