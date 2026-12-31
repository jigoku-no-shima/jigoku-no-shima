extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MENU_THEME := preload("res://menu/menu_theme.tres")
const SHOP_THEME := preload("res://shop/shop_theme.tres")


func after_each() -> void:
	if Dialogue.active:
		Dialogue.hide_dialogue()
	get_tree().paused = false


func _button(look: Theme, variation: StringName = &"") -> Button:
	var button := Button.new()
	button.theme = look
	button.theme_type_variation = variation
	button.text = "Resume"
	button.size = Vector2(200, 46)
	add_child_autofree(button)
	return button


func _panel(color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = color
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size = Vector2(200, 100)
	add_child_autofree(panel)
	return panel


func _ink(control: Control) -> Node2D:
	return control.get_node_or_null(^"MenuInk") as Node2D


func _inked(control: Control) -> bool:
	return _ink(control) != null and _ink(control).visible


func _fire(control: Control) -> float:
	return _ink(control).get_instance_shader_parameter(&"fire")


func _drawn() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func test_the_chosen_button_catches_fire_and_its_neighbor_does_not() -> void:
	var first := _button(MENU_THEME)
	var second := _button(MENU_THEME)
	var smallest := first.get_combined_minimum_size()
	first.grab_focus()
	await _drawn()
	assert_true(_inked(first))
	assert_null(_ink(second))
	assert_eq(first.get_child_count(), 0, "screens never see the extra child")
	assert_eq(first.get_combined_minimum_size(), smallest, "no layout jump")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _fire(first) == 1.0, 2.0))
	second.grab_focus()
	await _drawn()
	assert_false(_inked(first))
	assert_true(_inked(second))


func test_it_works_while_the_game_is_paused() -> void:
	get_tree().paused = true
	Dialogue.show_dialogue("Hello", ["Shop", "Goodbye"] as Array[String])
	await _drawn()
	var choices := Dialogue.option_box.get_children()
	assert_true(_inked(choices[0]))
	assert_false(_inked(choices[1]))
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _fire(choices[0]) == 1.0, 2.0))
	Dialogue._step(1)
	await _drawn()
	assert_false(_inked(choices[0]))
	assert_true(_inked(choices[1]))


func test_rows_with_an_icon_keep_their_outline() -> void:
	var row := _button(SHOP_THEME, &"ShopRow")
	row.grab_focus()
	await _drawn()
	assert_null(_ink(row))


func test_an_open_tab_has_ink_but_no_fire() -> void:
	var tab := _button(MENU_THEME)
	tab.toggle_mode = true
	tab.button_pressed = true
	await _drawn()
	assert_true(_inked(tab))
	assert_eq(_fire(tab), 0.0)


func test_leaving_an_open_tab_early_puts_its_fire_out() -> void:
	var tab := _button(MENU_THEME)
	tab.toggle_mode = true
	tab.button_pressed = true
	tab.grab_focus()
	await _drawn()
	assert_between(_fire(tab), 0.001, 0.99, "still catching fire")
	tab.release_focus()
	await _drawn()
	assert_true(_inked(tab), "an open tab keeps its ink")
	await wait_seconds(0.4)
	assert_eq(_fire(tab), 0.0)


func test_only_solid_dark_boxes_get_a_torn_edge() -> void:
	var talk := _panel(Color(0.047, 0.047, 0.059, 0.62))
	var tray := _panel(Color(0.047, 0.047, 0.059, 0.32))
	var other := _panel(Color(0.4, 0.1, 0.1, 1.0))
	await _drawn()
	assert_true(_inked(talk))
	assert_null(_ink(tray))
	assert_null(_ink(other))
	talk.size = Vector2(320, 140)
	await _drawn()
	assert_eq(_ink(talk).get_instance_shader_parameter(&"box"), Vector2(320, 140), "follows its box")
