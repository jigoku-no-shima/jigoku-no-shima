extends GutTest

const MAP := preload("res://levels/map/map.tscn")
const SIGNS: Array[NodePath] = [^"Pass/Camp/Signpost", ^"Forest/Waymarks/Signpost", ^"Stream/Signpost", ^"RiceFields/Signpost"]
const BOARD := Rect2(-0.53, 1.06, 1.06, 0.31)

var _signs: Array[Node3D] = []


func before_all() -> void:
	var map := MAP.instantiate()
	for path in SIGNS:
		var post: Node3D = map.get_node(path)
		post.owner = null
		post.get_parent().remove_child(post)
		_signs.append(post)
	map.free()
	for post in _signs:
		add_child(post)
	await wait_process_frames(2)


func after_all() -> void:
	for post in _signs:
		post.free()


func test_signs_show_their_text() -> void:
	for i in _signs.size():
		var label: Label3D = _signs[i].get_node(^"Text")
		assert_ne(label.text.strip_edges(), "", "%s has words" % SIGNS[i])
		var words: String = _signs[i].text
		var slanted := 0
		for arrow: String in _signs[i].SLANTED:
			slanted += words.count(arrow)
			words = words.replace(arrow, _signs[i].BLANK)
		assert_eq(label.text, words, "%s shows its own text" % SIGNS[i])
		assert_eq(label.get_child_count(), slanted, "%s draws its slanted arrows" % SIGNS[i])


func test_font_has_every_character() -> void:
	for i in _signs.size():
		var label: Label3D = _signs[i].get_node(^"Text")
		for letter in label.text.replace("\n", ""):
			assert_true(label.font.has_char(letter.unicode_at(0)), "%s has a glyph for '%s'" % [SIGNS[i], letter])


func test_text_fits_the_board() -> void:
	for i in _signs.size():
		var label: Label3D = _signs[i].get_node(^"Text")
		var box := label.get_aabb()
		var drawn := Rect2(label.position.x + box.position.x, label.position.y + box.position.y, box.size.x, box.size.y)
		assert_gt(box.size.x, 0.1, "%s draws something" % SIGNS[i])
		assert_true(BOARD.encloses(drawn), "%s text %s is inside the board" % [SIGNS[i], drawn])
