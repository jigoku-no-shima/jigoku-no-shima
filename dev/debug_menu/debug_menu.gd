extends CanvasLayer

const DebugGame := preload("res://dev/debug_menu/debug_game.gd")
const Places := preload("res://dev/debug_menu/places.gd")
const Story := preload("res://dev/debug_menu/story_state.gd")
const TABS: Array[String] = ["Player", "Travel", "Story", "Fights", "Items", "World"]
const BOX := Color(0.047, 0.047, 0.059, 0.92)
const WIDE := 630.0
const HOURS: Array[Array] = [["Sunrise", 5.5], ["Noon", 12.0], ["Sunset", 18.5], ["Midnight", 0.0]]
const SPEEDS: Array[Array] = [["10%", 0.1], ["25%", 0.25], ["50%", 0.5], ["Normal", 1.0], ["200%", 2.0], ["300%", 3.0]]
const COINS: Array[int] = [10, 100, 1000]

var debug: DebugGame
var paused_before := false
var _tab := 0
var _mission := &"-"
var _search := ""
var _tabs: Array[Button] = []
var _screen := Control.new()
var _page := VBoxContainer.new()
var _top := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _note := Label.new()
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _muted: Array[Node] = []


func _ready() -> void:
	layer = 115
	hide()
	_screen.theme = load("res://menu/menu_theme.tres")
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_screen)
	var panel := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = BOX
	look.set_corner_radius_all(4)
	look.set_content_margin_all(22.0)
	panel.add_theme_stylebox_override(&"panel", look)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 20.0
	panel.offset_right = 20.0 + WIDE
	panel.offset_top = 20.0
	panel.offset_bottom = -20.0
	_screen.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 12)
	panel.add_child(rows)
	var title := Label.new()
	title.theme_type_variation = &"MenuHeading"
	title.text = "Test Menu"
	rows.add_child(title)
	var halves := HBoxContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	halves.add_theme_constant_override(&"separation", 20)
	rows.add_child(halves)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 110.0
	halves.add_child(side)
	for i in TABS.size():
		var tab := _button(side, TABS[i], _show_tab.bind(i))
		tab.toggle_mode = true
		_tabs.append(tab)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 10)
	halves.add_child(right)
	right.add_child(_top)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		room.add_theme_constant_override(edge, 8)
	_scroll.add_child(room)
	_page.add_theme_constant_override(&"separation", 4)
	room.add_child(_page)
	_note.theme_type_variation = &"MenuNote"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_note)


func is_open() -> bool:
	return visible


func open() -> void:
	paused_before = get_tree().paused
	_mouse_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	for node in debug.game.get_children() + [Dialogue]:
		if node.is_processing_input():
			node.set_process_input(false)
			_muted.append(node)
	show()
	_say("")
	_show_tab(_tab)


func close() -> void:
	if not visible:
		return
	hide()
	for node in _muted:
		if is_instance_valid(node):
			node.set_process_input(true)
	_muted.clear()
	Input.set_mouse_mode(_mouse_before)
	get_tree().paused = paused_before


func _say(text: String) -> void:
	_note.text = text if text != "" else "F1 or Escape to close. Nothing here touches your saves."


func _show_tab(which: int) -> void:
	if which != _tab:
		_search = ""
	_tab = which
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == which)
	_scroll.scroll_vertical = 0
	_clear(_top)
	_clear(_page)
	match TABS[which]:
		"Player":
			_show_player()
		"Travel":
			_add_search()
			_show_travel()
		"Story":
			_show_story()
		"Fights":
			_show_fights()
		"Items":
			_show_coins()
			_add_search()
			_show_items()
		"World":
			_show_world()


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _live(action: Callable) -> void:
	var reason := debug.busy_reason()
	if reason == "":
		action.call()
	else:
		_say(reason)


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 16)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _section(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"MenuSection"
	label.uppercase = true
	label.text = text
	label.custom_minimum_size.y = 26.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_page.add_child(label)


func _words(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"MenuNote"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	_page.add_child(label)


func _row(parent: Node) -> HFlowContainer:
	var row := HFlowContainer.new()
	parent.add_child(row)
	return row


func _switch(text: String, on: bool, change: Callable, needs_player := false) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = on
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 16)
	var write := func(now: bool) -> void: button.text = "%s:  %s" % [text, "On" if now else "Off"]
	write.call(on)
	button.toggled.connect(func(now: bool) -> void:
		if needs_player and debug.busy_reason() != "":
			button.set_pressed_no_signal(not now)
			_say(debug.busy_reason())
			return
		change.call(now)
		write.call(now))
	_page.add_child(button)


func _slider(least: float, most: float, step: float, value: float, write: Callable, change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_page.add_child(row)
	var slider := HSlider.new()
	slider.min_value = least
	slider.max_value = most
	slider.step = step
	slider.value = value
	slider.scrollable = false
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.y = 36.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var label := Label.new()
	label.custom_minimum_size.x = 84.0
	label.text = write.call(value)
	row.add_child(label)
	slider.value_changed.connect(func(now: float) -> void:
		label.text = write.call(now)
		change.call(now))


func _add_search() -> void:
	var field := LineEdit.new()
	field.placeholder_text = "Search"
	field.text = _search
	field.clear_button_enabled = true
	field.text_changed.connect(func(text: String) -> void:
		_search = text
		_scroll.scroll_vertical = 0
		_clear(_page)
		if TABS[_tab] == "Travel":
			_show_travel()
		else:
			_show_items())
	_top.add_child(field)
	field.grab_focus()
	field.caret_column = _search.length()


func _found(text: String) -> bool:
	return _search == "" or text.containsn(_search.strip_edges())


func _show_player() -> void:
	_switch("Fly through walls", debug.cheats[&"fly"], func(on: bool) -> void: debug.set_cheat(&"fly", on), true)
	_words("Move as usual. Space goes up, Ctrl goes down, Shift is three times as fast. Nothing can hurt you while you fly.")
	_section("Flying speed")
	_slider(3.0, 80.0, 1.0, debug.fly_speed, func(now: float) -> String: return "%d m/s" % now, func(now: float) -> void: debug.fly_speed = now)
	_section("Safety")
	_switch("Can't die", debug.cheats[&"no_death"], func(on: bool) -> void: debug.set_cheat(&"no_death", on))
	_switch("Endless stamina", debug.cheats[&"stamina"], func(on: bool) -> void: debug.set_cheat(&"stamina", on))
	_section("On screen")
	_switch("Show info", debug.cheats[&"info"], func(on: bool) -> void: debug.set_cheat(&"info", on))
	_words("Frame rate, your position, the quest step and the nearest enemy.")


func _show_travel() -> void:
	for area: Array in Places.PLACES:
		var hits: Array = area[1].filter(func(place: Array) -> bool: return _found(place[0]) or _found(area[0]))
		if hits.is_empty():
			continue
		_section(area[0])
		for place: Array in hits:
			_button(_page, place[0], func() -> void: _live(debug.travel.bind(place[1], place[2])))
	_section("Here")
	_button(_page, "Copy my position", func() -> void:
		var at := debug.player.global_position
		DisplayServer.clipboard_set("Vector3(%.1f, %.1f, %.1f)" % [at.x, at.y, at.z])
		_say("Copied %.1f, %.1f, %.1f" % [at.x, at.y, at.z]))


func _show_story() -> void:
	_words("Starts the game again at that point, with the quests, rewards, coins and beaten bosses a player has by then. Click a mission to pick a step.")
	_switch("Keep my items when I jump", debug.keep_bag, func(on: bool) -> void: debug.keep_bag = on)
	_section("Main story")
	for id in Story.MAIN:
		_add_mission(id)
	_button(_page, "After the story", func() -> void: debug.start(&"", 0))
	_section("Side quests")
	for id in Story.SIDE:
		_add_mission(id)


func _add_mission(id: StringName) -> void:
	var mission := Missions.get_mission(id)
	var button := _button(_page, mission.title, func() -> void:
		_mission = &"-" if _mission == id else id
		var at := _scroll.scroll_vertical
		_show_tab(_tab)
		await get_tree().process_frame
		_scroll.scroll_vertical = at)
	button.toggle_mode = true
	button.set_pressed_no_signal(id == _mission)
	if id != _mission:
		return
	for i in mission.steps.size():
		var step := _button(_page, "      %d.  %s" % [i + 1, Missions.step_text(id, i)], func() -> void: debug.start(id, i))
		step.add_theme_font_size_override(&"font_size", 14)
		step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_fights() -> void:
	_words("Start and the phase buttons take you to the fight, also when the boss is already beaten. In a fight, a later phase starts right there.")
	for row: Array in Places.BOSSES:
		_section(row[0])
		var line := _row(_page)
		_button(line, "Start", func() -> void: debug.start(row[2], row[3]))
		_button(line, "Phase 2", func() -> void: debug.set_phase(row, 2))
		_button(line, "Phase 3", func() -> void: debug.set_phase(row, 3))
		_button(line, "Beat", func() -> void:
			if debug.is_in_fight(row[1]):
				_live(debug.beat_boss.bind(row[1]))
			else:
				_say("Start the fight with %s first." % row[0]))
	_section("Other enemies")
	_switch("No enemies", debug.cheats[&"no_enemies"], func(on: bool) -> void: debug.set_cheat(&"no_enemies", on))
	_words("Bosses stay.")


func _show_coins() -> void:
	var line := _row(_top)
	for amount in COINS:
		_button(line, "+%d coins" % amount, func() -> void:
			Money.add(amount, true)
			_say("You have %d coins." % Money.balance))


func _show_items() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	_page.add_child(grid)
	var items := Items.all().filter(func(item: ItemData) -> bool: return item.icon != null and _found(item.display_name))
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return a.display_name < b.display_name)
	for item: ItemData in items:
		var button := _button(grid, item.display_name, _give.bind(item))
		button.icon = item.icon
		button.add_theme_constant_override(&"icon_max_width", 28)
		button.add_theme_font_size_override(&"font_size", 14)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true


func _give(item: ItemData) -> void:
	if Inventory.add(item.id, 1):
		_say("Gave you %s. You have %d." % [item.display_name, Inventory.count(item.id)])
	elif item.unique and Inventory.count(item.id) > 0:
		_say("You can only have one %s." % item.display_name)
	else:
		_say("Your bag is full.")


func _show_world() -> void:
	_section("Time of day")
	_slider(0.0, 23.75, 0.25, snappedf(debug.hour(), 0.25), _clock_text, debug.set_hour)
	var times := _row(_page)
	for time: Array in HOURS:
		_button(times, time[0], func() -> void:
			debug.set_hour(time[1])
			_show_tab(_tab))
	_switch("Stop the clock", debug.cheats[&"clock"], func(on: bool) -> void: debug.set_cheat(&"clock", on))
	_section("Game speed")
	var speeds := _row(_page)
	for speed: Array in SPEEDS:
		var button := _button(speeds, speed[0], func() -> void:
			debug.set_speed(speed[1])
			_show_tab(_tab))
		button.toggle_mode = true
		button.set_pressed_no_signal(is_equal_approx(debug.game_speed, speed[1]))
	_section("Freeze")
	_button(_page, "Freeze and look around", func() -> void: _live(debug.look_around))
	_words("Everything stands still and you fly a free camera. F1 or Escape brings you back here.")
	_section("What the camera draws")
	_switch("View from above", debug.cheats[&"bird"], func(on: bool) -> void: debug.set_cheat(&"bird", on))
	_words("A second picture shows only what is in the camera's view. Yellow lines mark that view. The game runs slower while it is on.")
	_switch("Real ground and sea", debug.cheats[&"bird_real"], func(on: bool) -> void: debug.set_cheat(&"bird_real", on))
	_words("Off, ground and sea are cut at the yellow lines. On, you see the bigger pieces Godot really draws.")


func _clock_text(now: float) -> String:
	var minutes := roundi(now * 60.0) % 1440
	var hour := minutes / 60
	return "%d:%02d %s" % [12 if hour % 12 == 0 else hour % 12, minutes % 60, "AM" if hour < 12 else "PM"]
