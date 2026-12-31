extends GutTest

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
const NO_ICON: Array[StringName] = [&"temp_cube"]


func test_every_item_has_its_own_icon() -> void:
	var seen := {}
	for item in Items.all():
		if item.id in NO_ICON or item.resource_path == "":
			continue
		assert_not_null(item.icon, String(item.id))
		if item.icon != null:
			assert_false(seen.has(item.icon.resource_path), String(item.id))
			seen[item.icon.resource_path] = true


func test_icons_have_mipmaps() -> void:
	for item in Items.all():
		if item.icon != null:
			assert_true(item.icon.get_image().has_mipmaps(), String(item.id))


func test_bag_slot_smooths_its_icon_with_mipmaps() -> void:
	var slot: Button = add_child_autofree(SLOT_SCENE.instantiate())
	assert_eq(slot.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
