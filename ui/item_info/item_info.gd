class_name ItemInfo
extends PanelContainer

const THEME := preload("res://ui/theme.tres")
const BOLD := preload("res://menu/fonts/OpenSans-Bold.ttf")
const REGULAR := preload("res://menu/fonts/OpenSans-Regular.ttf")
const TEXT_WIDTH := 200.0
const MARGIN := 14
const GAP := 10.0
const EDGE := 8.0
const NAME_SIZE := 17
const LINE_SIZE := 14
const DESCRIPTION_SIZE := 13
const BETTER := Color(0.56, 0.84, 0.5)
const WORSE := Color(0.94, 0.47, 0.42)
const SOFT_ALPHA := 0.62
const DESCRIPTION_ALPHA := 0.6
const PICTURE_SIZE := Vector2(304, 228)
const KINDS := {&"right_hand": "Weapon", &"left_hand": "Shield", &"both_hands": "Two hands · Weak block", &"head": "Hat", &"chest": "Armor", &"legs": "Legs", &"feet": "Feet", &"waist_right": "Belt"}
const STATS := {&"attack_power": "Attack", &"max_health": "Max Health", &"max_stamina": "Max Stamina", &"move_speed": "Move Speed", &"jump_velocity": "Jump"}
const PARRY := "Parry window"
const HANDS: Array[StringName] = [&"right_hand", &"left_hand"]

var _box := VBoxContainer.new()
var _beside := Rect2()


func _init() -> void:
	theme = THEME
	mouse_filter = MOUSE_FILTER_IGNORE
	var style := THEME.get_stylebox(&"panel", &"PanelContainer").duplicate() as StyleBoxFlat
	style.set_content_margin_all(MARGIN)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 12
	add_theme_stylebox_override(&"panel", style)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.custom_minimum_size.x = TEXT_WIDTH
	_box.add_theme_constant_override(&"separation", 3)
	add_child(_box)
	resized.connect(_place)
	hide()


func show_item(item: ItemData, beside: Rect2) -> void:
	_beside = beside
	_fill(item)
	show()
	reset_size()
	_place()


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for row in _box.get_children():
		if row is Label:
			out.append((row as Label).text)
		elif row is HBoxContainer:
			var parts := PackedStringArray()
			for part: Label in row.get_children():
				parts.append(part.text)
			out.append(" ".join(parts))
	return out


static func replaced_by(item: EquipmentData, equipment: EquipmentComponent) -> Array[EquipmentData]:
	var slots: Array[StringName] = [item.slot]
	if item.slot == &"both_hands":
		slots.append_array(HANDS)
	elif item.slot in HANDS:
		slots.append(&"both_hands")
	var out: Array[EquipmentData] = []
	for slot in slots:
		var worn := equipment.get_equipped(slot)
		if worn != null and worn != item:
			out.append(worn)
	return out


static func number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func _fill(item: ItemData) -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_add_label(item.display_name, NAME_SIZE, BOLD, Color.WHITE)
	var kind_text := kind(item)
	if kind_text != "":
		_add_subheader(kind_text)
	var bonus_rows := bonuses(item)
	var changes := change(item, get_tree().get_first_node_in_group(&"player") as Player)
	if not bonus_rows.is_empty() or not changes.is_empty():
		_add_rule()
	for bonus: Array in bonus_rows:
		_add_pair(bonus[0], bonus[1], Color.WHITE, bonus.size() < 3)
	if not changes.is_empty():
		if not bonus_rows.is_empty():
			_add_space()
		_add_subheader(changes["title"])
		for row: Array in changes["rows"]:
			_add_pair(row[0], row[1], row[2])
	if item.picture != null:
		_add_picture(item.picture)
	if item.description != "":
		_add_rule()
		var text := _add_label(item.description, DESCRIPTION_SIZE, REGULAR, Color(1, 1, 1, DESCRIPTION_ALPHA))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = TEXT_WIDTH
		text.size.x = TEXT_WIDTH
		text.get_line_count()
		text.update_minimum_size()


static func kind(item: ItemData) -> String:
	if item is TonicData:
		return "Tonic"
	if item is FoodData:
		return "Food"
	if item is EquipmentData:
		return KINDS.get((item as EquipmentData).slot, "")
	if item.category == ItemData.Category.ENEMY_DROP:
		return "Enemy drop"
	return ""


static func bonuses(item: ItemData) -> Array:
	var rows := []
	if item is TonicData:
		return (item as TonicData).rows()
	if item is FoodData:
		var food := item as FoodData
		rows.append([number(food.heal), "Heals", true])
		if food.stamina > 0.0:
			rows.append(["+" + number(food.stamina), "Stamina"])
		return rows
	var gear := item as EquipmentData
	if gear == null:
		return rows
	var mine: Array[EquipmentData] = [gear]
	var totals := _totals(mine, 1.0)
	for stat: StringName in STATS:
		for type: int in StatModifier.ModifierType.values():
			var total: float = totals.get(_key(stat, type), 0.0)
			if not is_zero_approx(total):
				rows.append([_signed(total, type), STATS[stat]])
	if gear.parry_window > 0.0:
		rows.append(["%.2f s" % gear.parry_window, PARRY])
	return rows


static func change(item: ItemData, player: Player) -> Dictionary:
	var gear := item as EquipmentData
	if gear == null or item is FoodData:
		return {}
	if player == null:
		return {}
	if player.equipment.is_equipped(gear):
		return {"title": "Equipped", "rows": []}
	var replaced := replaced_by(gear, player.equipment)
	if replaced.is_empty():
		return {}
	var mine: Array[EquipmentData] = [gear]
	var totals := _totals(mine, 1.0)
	var taken := _totals(replaced, -1.0)
	for key: String in taken:
		totals[key] = totals.get(key, 0.0) + taken[key]
	var rows := []
	for stat: StringName in STATS:
		for type: int in StatModifier.ModifierType.values():
			var delta: float = totals.get(_key(stat, type), 0.0)
			if not is_zero_approx(delta):
				rows.append([_signed(delta, type), STATS[stat], BETTER if delta > 0.0 else WORSE])
	var parry := gear.parry_window
	for worn in replaced:
		parry -= worn.parry_window
	if not is_zero_approx(parry):
		rows.append(["%+.2f s" % parry, PARRY, BETTER if parry > 0.0 else WORSE])
	if rows.is_empty():
		rows.append(["No change", "", Color(1, 1, 1, SOFT_ALPHA)])
	var names := PackedStringArray()
	for worn in replaced:
		names.append(worn.display_name)
	return {"title": "vs " + " and ".join(names), "rows": rows}


static func _totals(items: Array[EquipmentData], sign_of: float) -> Dictionary:
	var totals := {}
	for gear in items:
		for mod in gear.modifiers:
			var key := _key(StringName(mod.stat_name), mod.type)
			totals[key] = totals.get(key, 0.0) + mod.value * sign_of
	return totals


static func _key(stat: StringName, type: int) -> String:
	return "%s/%d" % [stat, type]


static func _signed(value: float, type: int) -> String:
	var shown := number(absf(value * 100.0 if type == StatModifier.ModifierType.PERCENT else value))
	var suffix := "%" if type == StatModifier.ModifierType.PERCENT else ""
	return ("+" if value > 0.0 else "-") + shown + suffix


func _place() -> void:
	if not visible or not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var x := _beside.end.x + GAP
	if x + size.x > view.x - EDGE:
		x = _beside.position.x - GAP - size.x
	var y := clampf(_beside.position.y, EDGE, maxf(EDGE, view.y - EDGE - size.y))
	global_position = Vector2(maxf(x, EDGE), y)


func _add_label(text: String, font_size: int, font: Font, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	_box.add_child(label)
	return label


func _add_picture(picture: Texture2D) -> void:
	var frame := TextureRect.new()
	frame.texture = picture
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size = PICTURE_SIZE
	_box.add_child(frame)


func _add_subheader(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SubheaderLabel"
	label.uppercase = true
	_box.add_child(label)


func _add_pair(strong: String, soft: String, color: Color, strong_first := true) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	var bold := Label.new()
	bold.text = strong
	bold.add_theme_font_override(&"font", BOLD)
	bold.add_theme_font_size_override(&"font_size", LINE_SIZE)
	bold.add_theme_color_override(&"font_color", color)
	var light := Label.new()
	light.text = soft
	light.add_theme_font_override(&"font", REGULAR)
	light.add_theme_font_size_override(&"font_size", LINE_SIZE)
	light.add_theme_color_override(&"font_color", Color(color, SOFT_ALPHA))
	for part in ([bold, light] if strong_first else [light, bold]):
		if part.text != "":
			row.add_child(part)
		else:
			part.free()
	_box.add_child(row)


func _add_rule() -> void:
	var rule := HSeparator.new()
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	rule.add_theme_constant_override(&"separation", 14)
	_box.add_child(rule)


func _add_space() -> void:
	var space := Control.new()
	space.mouse_filter = MOUSE_FILTER_IGNORE
	space.custom_minimum_size.y = 6
	_box.add_child(space)
