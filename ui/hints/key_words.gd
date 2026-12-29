## Words on brush strokes, one a line, with each key name in an ink square
class_name KeyWords
extends Label

const STROKE := 30.0
const STROKE_ENDS := Vector2(18.0, 16.0)
const KEY_GAP := 3.0
const KEY_WASH := Color(0.1, 0.14, 0.18, 1.0)
const SWEEP_TIME := 0.22
const PROMPT := "^Press (.+?) to "

## Widest line before it wraps. 0 never wraps
@export var widest := 0.0
@export_range(0.0, 1.0) var key_fire := 0.0
@export var line_height := 36.0
@export var key_tall := 25.0
@export var key_ends := 8.0
@export_range(0.0, 1.0) var key_line := 0.95
## Off leaves only the key squares, for words already on ink
@export var stroked := true
## Least width, to line up in a table
@export var narrowest := 0.0

var _keys: Array[String] = []
var _strokes: Array[Control] = []
var _sweep: Tween

func _ready() -> void:
	self_modulate.a = 0.0
	text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	visibility_changed.connect(play)
	_lay_out()

func show_words(words: String, keys: Array[String] = []) -> void:
	if words == text and keys == _keys:
		return
	text = words
	_keys.assign(keys)
	_lay_out()

## Strokes brush themselves in
func play() -> void:
	if not is_visible_in_tree() or _strokes.is_empty():
		return
	if _sweep:
		_sweep.kill()
	_sweep = create_tween().set_parallel()
	for stroke in _strokes:
		_sweep.tween_property(stroke, ^"instance_shader_parameters/drawn", 1.0, SWEEP_TIME).from(0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _lay_out() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_strokes.clear()
	if text.is_empty():
		return
	var rows: Array[Array] = []
	var pressed := RegEx.create_from_string(PROMPT)
	var waiting := _keys.duplicate()
	for line in text.split("\n"):
		var found := pressed.search(line)
		if found != null:
			waiting.push_front(found.get_string(1))
		rows.append_array(_wrap(_split(line, waiting)))
	var wide := 0.0
	for row in rows:
		wide = maxf(wide, _width(row))
	var ends := STROKE_ENDS if stroked else Vector2.ZERO
	custom_minimum_size = Vector2(maxf(ceilf(wide) + ends.x + ends.y, narrowest), rows.size() * line_height)
	for i in rows.size():
		var start := ends.x + ((wide - _width(rows[i])) / 2.0 if horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
		_add_row(rows[i], Vector2(start, i * line_height))

## Parts of a line: plain words and keys, each with the spaces ahead of it
func _split(line: String, waiting: Array[String]) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var at := 0
	while at < line.length():
		var spaces := 0
		while at < line.length() and line[at] == " ":
			spaces += 1
			at += 1
		var glued := false
		while at < line.length() and line[at] != " ":
			var key: String = waiting.front() if not waiting.is_empty() else ""
			var ends := at + key.length()
			if key != "" and line.substr(at, key.length()) == key and (ends == line.length() or not _is_letter(line[ends])):
				waiting.pop_front()
				parts.append({"text": key, "key": true, "spaces": spaces, "glued": glued})
				at = ends
			else:
				var from := at
				while at < line.length() and line[at] != " ":
					at += 1
				parts.append({"text": line.substr(from, at - from), "key": false, "spaces": spaces, "glued": glued})
			spaces = 0
			glued = true
	return parts

func _is_letter(sign_text: String) -> bool:
	return sign_text.to_lower() != sign_text.to_upper() or sign_text.is_valid_int()

func _wrap(parts: Array[Dictionary]) -> Array[Array]:
	var rows: Array[Array] = [[]]
	for i in parts.size():
		var word := [parts[i]]
		for next in range(i + 1, parts.size()):
			if not parts[next]["glued"]:
				break
			word.append(parts[next])
		if widest > 0.0 and not parts[i]["glued"] and not rows[-1].is_empty() and _width(rows[-1]) + _width(word) > widest:
			rows.append([])
		if rows[-1].is_empty():
			parts[i]["spaces"] = 0
		rows[-1].append(parts[i])
	return rows

func _width(row: Array) -> float:
	var wide := 0.0
	for part: Dictionary in row:
		wide += _ahead(part) + _part_width(part)
	return wide

func _ahead(part: Dictionary) -> float:
	return _text_width(" ") * part["spaces"] + (KEY_GAP if part["key"] and part["spaces"] > 0 else 0.0)

func _part_width(part: Dictionary) -> float:
	var wide := _text_width(part["text"])
	return maxf(wide + key_ends * 2.0, key_tall) + KEY_GAP if part["key"] else wide

func _text_width(words: String) -> float:
	return get_theme_font(&"font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")).x

func _add_row(row: Array, at: Vector2) -> void:
	if stroked:
		var stroke := _box(Vector2(at.x - STROKE_ENDS.x, at.y + (line_height - STROKE) / 2.0), Vector2(_width(row) + STROKE_ENDS.x + STROKE_ENDS.y, STROKE), StatBar.LOOK)
		stroke.draw.connect(func() -> void: StatBar.draw_ink(stroke, Rect2(Vector2.ZERO, stroke.size), 0.0, 0.0, 0.0, 1.0))
		stroke.set_instance_shader_parameter(&"drawn", 1.0)
		_strokes.append(stroke)
	var x := at.x
	for part: Dictionary in row:
		x += _ahead(part)
		var wide := _part_width(part)
		if part["key"]:
			wide -= KEY_GAP
			var square := _box(Vector2(x, at.y + (line_height - key_tall) / 2.0), Vector2(wide, key_tall), InventorySlot.LOOK)
			square.set_instance_shader_parameter(&"wash", KEY_WASH)
			square.set_instance_shader_parameter(&"line", key_line)
			square.set_instance_shader_parameter(&"fire", key_fire)
			square.draw.connect(func() -> void: square.draw_rect(Rect2(Vector2.ZERO, square.size).grow(StatBar.PAD), Color.WHITE))
			wide += KEY_GAP
		var words := Label.new()
		words.text = part["text"]
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_theme_color_override(&"font_color", Color.WHITE if part["key"] else get_theme_color(&"font_color"))
		words.add_theme_font_size_override(&"font_size", get_theme_font_size(&"font_size"))
		add_child(words)
		words.position = Vector2(x, at.y)
		words.size = Vector2(wide - (KEY_GAP if part["key"] else 0.0), line_height)
		x += wide

func _box(at: Vector2, box: Vector2, look: Material) -> Control:
	var node := Control.new()
	node.material = look
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.position = at
	node.size = box
	node.set_instance_shader_parameter(&"box", box)
	add_child(node)
	return node
