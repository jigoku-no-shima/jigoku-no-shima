## Words beside the slots: what the pointed item is, what it gives, and what it would replace
extends VBoxContainer

@onready var _name: Label = $Name
@onready var _kind: Label = $Kind
@onready var _gives: VBoxContainer = $Gives
@onready var _section: Label = $Section
@onready var _instead: Label = $Instead
@onready var _change: VBoxContainer = $Change
@onready var _text: Label = $Text


func show_item(item: ItemData, player: Player) -> void:
	_name.text = item.display_name
	_kind.text = ItemInfo.kind(item)
	_fill(_gives, ItemInfo.bonuses(item).map(func(row: Array) -> Array: return [_words(row[0], row[1], row.size() < 3), Color.WHITE]))
	var change := ItemInfo.change(item, player)
	_section.text = ""
	_instead.text = ""
	if not change.is_empty():
		var worn := (item as EquipmentData) != null and player.equipment.is_equipped(item)
		_section.text = "Equipped" if worn else "Instead of"
		if not worn:
			var names := PackedStringArray()
			for other in ItemInfo.replaced_by(item, player.equipment):
				names.append(other.display_name)
			_instead.text = " and ".join(names)
	_fill(_change, change.get("rows", []).map(func(row: Array) -> Array: return [_words(row[0], row[1], true), row[2]]))
	_text.text = item.description
	_show_filled()


func show_empty(part: String, words: String) -> void:
	clear()
	_name.text = part
	_kind.text = words
	_show_filled()


func clear() -> void:
	for label: Label in [_name, _kind, _section, _instead, _text]:
		label.text = ""
	_fill(_gives, [])
	_fill(_change, [])
	_show_filled()


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for part in get_children():
		for label: Label in ([part] if part is Label else part.get_children()):
			if label.text != "":
				out.append(label.text)
	return out


func _words(strong: String, soft: String, strong_first: bool) -> String:
	return ("%s %s" % ([strong, soft] if strong_first else [soft, strong])).strip_edges()


func _fill(box: VBoxContainer, rows: Array) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()
	for row: Array in rows:
		var label := Label.new()
		label.text = row[0]
		label.theme_type_variation = &"MenuLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if row[1] != Color.WHITE:
			label.add_theme_color_override(&"font_color", row[1])
		box.add_child(label)


func _show_filled() -> void:
	for part in get_children():
		part.visible = part.get_child_count() > 0 if part is VBoxContainer else (part as Label).text != ""
