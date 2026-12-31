extends GutTest

const REFERENCE := "res://dev/test/cursor_ref/cursor_%d.png"


func test_size_and_tip_follow_screen_dpi() -> void:
	var cases := {96: [32, 2], 120: [40, 2], 144: [48, 3], 192: [64, 4]}
	for dpi: int in cases:
		var px := Cursor.size_for(dpi)
		assert_eq(px, cases[dpi][0], "size at %d DPI" % dpi)
		assert_eq(Cursor.tip_for(px), Vector2i(cases[dpi][1], cases[dpi][1]), "tip at %d DPI" % dpi)


func test_size_stays_in_bounds() -> void:
	assert_eq(Cursor.size_for(10), Cursor.MIN_PX)
	assert_eq(Cursor.size_for(2000), Cursor.MAX_PX)


func test_svg_text_comes_from_the_imported_texture() -> void:
	var texture: Resource = load("res://menu/cursor.svg")
	assert_true(texture is DPITexture, "imported as DPITexture")
	assert_string_contains((texture as DPITexture).get_source(), "clipPath")


func test_drawing_matches_the_reference_renders() -> void:
	for px in [32, 48]:
		var image := Cursor.render(px)
		assert_not_null(image, "%d px drawn" % px)
		if image == null:
			continue
		assert_eq(image.get_size(), Vector2i(px, px), "%d px size" % px)
		var reference := Image.load_from_file(ProjectSettings.globalize_path(REFERENCE % px))
		image.convert(Image.FORMAT_RGBA8)
		reference.convert(Image.FORMAT_RGBA8)
		var off := 0
		for y in px:
			for x in px:
				var a := image.get_pixel(x, y)
				var b := reference.get_pixel(x, y)
				if maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a))) > 0.02:
					off += 1
		assert_eq(off, 0, "%d px pixels off the reference" % px)


func test_tip_point_sits_on_the_dart() -> void:
	for px in [32, 40, 48, 64]:
		var image := Cursor.render(px)
		var tip := Cursor.tip_for(px)
		assert_gt(image.get_pixelv(tip).a, 0.0, "%d px tip drawn" % px)
		assert_eq(image.get_pixel(0, 0).a, 0.0, "%d px corner clear" % px)
