extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")


func before_all() -> void:
	Fixtures.register_items()


func test_catalog_item_registered_at_launch() -> void:
	assert_true(Items.exists(&"temp_cube"))
	assert_eq(Items.get_item(&"temp_cube").category, ItemData.Category.MISSION)


func test_registered_item_is_found() -> void:
	var item := Fixtures.make(&"t_found", ItemData.Category.CROP, 99, 10, 4)
	assert_true(Items.register(item))
	assert_true(Items.exists(&"t_found"))
	assert_eq(Items.get_item(&"t_found").buy_price, 10)
	assert_has(Items.all(), item)


func test_unknown_id_returns_null() -> void:
	assert_null(Items.get_item(&"bogus"))
	assert_push_error("unknown id bogus")
	assert_false(Items.exists(&"bogus"))


func test_null_rejected() -> void:
	assert_false(Items.register(null))
	assert_push_error("null item")


func test_duplicate_id_rejected() -> void:
	assert_false(Items.register(Fixtures.make(Fixtures.FISH, ItemData.Category.CROP)))
	assert_push_error("duplicate id test_fish")


func test_empty_id_rejected() -> void:
	assert_false(Items.register(Fixtures.make(&"", ItemData.Category.CROP)))
	assert_push_error("empty id")


func test_unset_category_rejected() -> void:
	assert_false(Items.register(Fixtures.make(&"t_unset", ItemData.Category.UNSET)))
	assert_push_error("category unset or unknown (0)")


func test_out_of_range_category_rejected() -> void:
	assert_false(Items.register(Fixtures.make(&"t_cat9", 9)))
	assert_push_error("category unset or unknown (9)")


func test_negative_price_rejected() -> void:
	assert_false(Items.register(Fixtures.make(&"t_negative", ItemData.Category.TOOL, 99, -1)))
	assert_push_error("negative price")


func test_max_stack_below_one_rejected() -> void:
	assert_false(Items.register(Fixtures.make(&"t_stack0", ItemData.Category.TOOL, 0)))
	assert_push_error("max_stack below 1")


func test_sell_at_or_above_buy_registers_with_warning() -> void:
	assert_true(Items.register(Fixtures.make(&"t_loop", ItemData.Category.TOOL, 99, 5, 5)))
	assert_push_warning("sells for 5, buys for 5")
