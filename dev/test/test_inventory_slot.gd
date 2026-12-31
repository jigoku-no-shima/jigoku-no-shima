extends GutTest

const SLOT_SCENE := preload("res://ui/inventory/inventory_slot.tscn")
const THEME := preload("res://ui/theme.tres")
const Fixtures := preload("res://dev/test/fixtures.gd")
const GEM := &"test_gem"
const ROCK := &"test_rock"
const ICON_PX := 128

var _slot: InventorySlot


func before_all() -> void:
	if not Items.exists(GEM):
		var gem := Fixtures.make(GEM, ItemData.Category.CROP)
		gem.display_name = "Gem"
		gem.icon = ImageTexture.create_from_image(Image.create_empty(ICON_PX, ICON_PX, false, Image.FORMAT_RGBA8))
		Items.register(gem)
	if not Items.exists(ROCK):
		var rock := Fixtures.make(ROCK, ItemData.Category.CROP)
		rock.display_name = "Rock"
		Items.register(rock)


func before_each() -> void:
	_slot = SLOT_SCENE.instantiate()
	_slot.theme = THEME
	add_child_autofree(_slot)


func _stack(id: StringName) -> Dictionary:
	return {"id": String(id), "count": 1}


func test_icon_replaces_the_name() -> void:
	_slot.show_stack(_stack(GEM))
	assert_eq(_slot.icon, Items.get_item(GEM).icon)
	assert_eq(_slot.text, "")
	assert_eq(_slot.tooltip_text, "", "item card replaces the tooltip")


func test_item_without_icon_shows_its_name() -> void:
	_slot.show_stack(_stack(ROCK))
	assert_null(_slot.icon)
	assert_eq(_slot.text, "Rock")
	assert_eq(_slot.tooltip_text, "", "item card replaces the tooltip")


func test_emptied_slot_drops_the_icon() -> void:
	_slot.show_stack(_stack(GEM))
	_slot.show_stack({})
	assert_null(_slot.icon)
	assert_eq(_slot.tooltip_text, "")


func test_full_size_icon_keeps_the_slot_size() -> void:
	_slot.show_stack(_stack(GEM))
	assert_eq(_slot.get_combined_minimum_size(), _slot.custom_minimum_size)
