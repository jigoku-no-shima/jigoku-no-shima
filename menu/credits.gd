class_name Credits
extends Control

signal closed

const DATA: CreditsData = preload("res://menu/credits.tres")
const INK_BACK := preload("res://ui/hud/ink_back.gd")
const HEADING_SIZE := 21
const HEADING_TALL := 44.0
const HEADING_INK := 34.0
const HEADING_ENDS := 26.0
const AUTO_SPEED := 30.0
const MANUAL_SPEED := 600.0
const LICENSE_FILES := {
	"Terrain3D": "res://addons/terrain_3d/LICENSE.txt",
	"Open Sans": "res://menu/fonts/OFL.txt",
	"Reggae One": "res://menu/fonts/ReggaeOne-OFL.txt",
}

@onready var _title: Label = $Column/Title
@onready var _scroll: ScrollContainer = $Column/Scroll
@onready var _list: VBoxContainer = $Column/Scroll/Pages/List
@onready var _licenses: RichTextLabel = $Column/Scroll/Pages/Licenses
@onready var _licenses_button: Button = $Column/Buttons/Licenses
@onready var _back_button: Button = $Column/Buttons/Back

var _leave_text := ""
var _rolled := false

func _ready() -> void:
	_licenses_button.pressed.connect(show_licenses)
	_back_button.pressed.connect(back)
	for heading: String in DATA.sections:
		_add_section(heading, DATA.sections[heading])

func open(leave_text: String = "") -> void:
	_leave_text = leave_text
	_back_button.text = "Back" if leave_text == "" else leave_text
	_show_page(false)
	show()

func close() -> void:
	hide()
	closed.emit()

func back() -> void:
	if _licenses.visible:
		_show_page(false)
		Dialogue.sounds.back()
	else:
		close()

func show_licenses() -> void:
	if _licenses.get_total_character_count() == 0:
		_fill_licenses()
	_show_page(true)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var bar := _scroll.get_v_scroll_bar()
	var axis := Input.get_axis(&"ui_up", &"ui_down")
	if axis != 0.0:
		bar.value += axis * MANUAL_SPEED * delta
	elif _list.visible and modulate.a == 1.0:
		bar.value += AUTO_SPEED * delta
	if _leave_text != "" and not _rolled and bar.max_value > bar.page and bar.value >= bar.max_value - bar.page:
		_rolled = true
		_back_button.grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		back()
		get_viewport().set_input_as_handled()
	else:
		MenuFocus.on_input(event, get_viewport())

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree():
		MenuFocus.on_unhandled_input(event, self)

func _show_page(licenses: bool) -> void:
	if licenses and _licenses_button.has_focus():
		_back_button.grab_focus()
	_title.text = "Licenses" if licenses else "Credits"
	_list.visible = not licenses
	_licenses.visible = licenses
	_licenses_button.visible = not licenses and _leave_text == ""
	_scroll.scroll_vertical = 0
	_rolled = false

func _add_section(heading: String, entries: PackedStringArray) -> void:
	if _list.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 28
		_list.add_child(gap)
	var title := _label(heading, &"MenuItemName")
	title.add_theme_font_size_override(&"font_size", HEADING_SIZE)
	title.custom_minimum_size.y = HEADING_TALL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ink := INK_BACK.new()
	ink.words = title
	ink.left = HEADING_ENDS
	ink.right = HEADING_ENDS
	ink.tall = HEADING_INK
	ink.show_behind_parent = true
	ink.mouse_filter = MOUSE_FILTER_IGNORE
	title.add_child(ink)
	_list.add_child(title)
	for entry in entries:
		var parts := entry.split(": ", true, 1)
		_list.add_child(_label(parts[0], &""))
		if parts.size() > 1:
			_list.add_child(_label(parts[1], &"MenuLabel"))

func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _fill_licenses() -> void:
	_add_license("Godot Engine", Engine.get_license_text())
	for license_name: String in LICENSE_FILES:
		_add_license(license_name, FileAccess.get_file_as_string(LICENSE_FILES[license_name]))
	var lines := PackedStringArray()
	for component: Dictionary in Engine.get_copyright_info():
		lines.append(component.name)
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				lines.append("Copyright (c) " + holder)
			lines.append("License: " + part.license)
		lines.append("")
	_add_license("Godot Engine third-party components", "\n".join(lines))
	var texts := Engine.get_license_info()
	for license_name: String in texts:
		_add_license(license_name, texts[license_name])

func _add_license(heading: String, text: String) -> void:
	_licenses.push_font_size(22)
	_licenses.add_text(heading + "\n\n")
	_licenses.pop()
	_licenses.add_text(text.strip_edges() + "\n\n\n")
