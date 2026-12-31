extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const SCREEN_SCENE := preload("res://systems/missions/mission_screen.tscn")
const PROMPT := "Press Left Click to give Stew\nPress G to drop Stew"

var _missions: Dictionary


func before_all() -> void:
	_missions = Missions.save_state()


func after_all() -> void:
	Missions.load_state(_missions)
	Inventory.load_state({})


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_prompt()


func _screen(state: Dictionary) -> CanvasLayer:
	Missions.load_state(state)
	var screen: CanvasLayer = add_child_autofree(SCREEN_SCENE.instantiate())
	screen.open()
	await get_tree().process_frame
	await get_tree().process_frame
	return screen


func _words(from: KeyWords) -> Array:
	return from.get_children().filter(func(node: Node) -> bool: return node is Label).map(func(label: Label) -> String: return label.text)


func _squares(from: KeyWords) -> int:
	return from.get_children().filter(func(node: Node) -> bool: return node is Control and node.material == InventorySlot.LOOK).size()


func test_a_prompt_puts_each_key_in_a_square_and_loses_no_word() -> void:
	Dialogue.show_prompt(PROMPT)
	assert_eq(Dialogue.prompt_label.text, PROMPT)
	assert_eq(_squares(Dialogue.prompt_label), 2)
	assert_eq(" ".join(_words(Dialogue.prompt_label)), PROMPT.replace("\n", " "))


func test_a_key_letter_inside_a_word_is_left_alone() -> void:
	var words := KeyWords.new()
	add_child_autofree(words)
	words.show_words("Put food in hand, then P to eat", ["P"] as Array[String])
	assert_eq(_squares(words), 1)
	assert_eq(_words(words)[0], "Put")


func test_long_hints_wrap_and_keep_every_word() -> void:
	var words := KeyWords.new()
	words.widest = 200.0
	add_child_autofree(words)
	var text := "Tab:\u00a0bag    M:\u00a0map    J:\u00a0missions and then some more words to read"
	words.show_words(text, ["Tab", "M", "J"] as Array[String])
	assert_eq(_squares(words), 3)
	assert_gt(words.custom_minimum_size.y, words.line_height)
	assert_lte(words.custom_minimum_size.x, 200.0 + KeyWords.STROKE_ENDS.x + KeyWords.STROKE_ENDS.y + 1.0)
	assert_eq("".join(_words(words)), text.replace(" ", ""))


func test_main_side_and_finished_missions_stand_apart() -> void:
	var screen := await _screen({"active": ["kairis_flower", "field_work"], "done": ["where_am_i", "seek_the_elder", "lost_kairi"], "tracked": "kairis_flower"})
	assert_eq(screen._selected, &"kairis_flower")
	assert_eq(screen._cards.get_child_count(), 2)
	assert_true(screen._rows[&"field_work"].visible)
	assert_false(screen._rows[&"kairis_flower"].visible)
	assert_eq(screen._done_list.get_child_count(), 3)
	assert_eq(screen._rows.keys().front(), &"field_work")
	assert_false(screen._seal.visible)
	screen._show_mission(&"lost_kairi")
	assert_true(screen._seal.visible)
	screen.close()


func test_an_item_reward_stays_secret_until_it_is_given() -> void:
	var done: Array = Missions._MISSIONS.map(func(mission: MissionData) -> String: return String(mission.id))
	done.erase("the_truth")
	var screen := await _screen({"active": ["the_truth"], "done": done})
	var halo := Items.get_item(&"halo")
	for label: Label in screen._reward_items.find_children("*", "Label", true, false):
		assert_ne(label.text, halo.display_name)
	for picture: TextureRect in screen._reward_items.find_children("*", "TextureRect", true, false):
		assert_ne(picture.texture, halo.icon)
	screen.close()


func test_every_mission_fits_the_page_and_has_a_picture() -> void:
	for mission: MissionData in Missions._MISSIONS:
		var screen := await _screen({"active": [String(mission.id), "the_boat" if mission.id != &"the_boat" else "kairis_flower"], "steps": {String(mission.id): mission.steps.size() - 1}, "done": []})
		screen._show_mission(mission.id)
		assert_true(screen._picture.visible, mission.id)
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return screen._detail.get_combined_minimum_size().y <= 122.0, 0.5), "%s, %s px" % [mission.id, screen._detail.get_combined_minimum_size().y])
		assert_lte(screen._name.get_minimum_size().x, 820.0, mission.id)
		var card: Button = screen._rows[mission.id]
		screen._show_mission(&"the_boat" if mission.id != &"the_boat" else &"kairis_flower")
		for small: bool in [false, true]:
			card.shrink(small)
			await get_tree().process_frame
			await get_tree().process_frame
			var font: Font = card._name.get_theme_font(&"font")
			assert_lte(font.get_string_size(mission.title, HORIZONTAL_ALIGNMENT_LEFT, -1, card._name.get_theme_font_size(&"font_size")).x, card._words.size.x, "%s small %s" % [mission.id, small])
		screen.close()
		screen.free()


func test_the_controls_table_paints_every_key() -> void:
	var controls: ControlsMenu = add_child_autofree((load("res://menu/controls_menu.tscn") as PackedScene).instantiate())
	controls.open()
	await get_tree().process_frame
	for entry: Dictionary in controls._cells:
		var words: KeyWords = entry["words"]
		var button: Button = entry["cell"]
		assert_eq(words.text, button.text)
		if button.text != ControlsMenu.NONE:
			assert_gt(_squares(words), 0, button.text)
		assert_lte(words.size.x, button.size.x + 4.0, button.text)
	var first: Button = controls._cells[0]["cell"]
	first.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(controls._cells[0]["words"].visible, "the lit cell shows its own dark words")
	first.release_focus()
	controls._start_capture(first, [&"run"], false)
	assert_eq(controls._cells[0]["words"].text, "Press a key", "also while the mouse took the focus away")
	assert_eq(_squares(controls._cells[0]["words"]), 0)
	controls._end_capture("")


func test_every_item_name_fits_the_shop_card() -> void:
	var details: Node = add_child_autofree((load("res://shop/shop.tscn") as PackedScene).instantiate())._details
	for item: ItemData in Items._ITEMS:
		details.show_item(item, 10, 0, "")
		assert_lte(details._name.get_minimum_size().x, details.NAME_ROOM, item.display_name)
