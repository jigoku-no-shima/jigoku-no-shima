@tool
extends StaticBody3D

const SLANTED: Dictionary[String, float] = {"↖": 45.0, "↗": -45.0, "↙": 135.0, "↘": -135.0}
const BLANK := "\u3000"
const ARROW_LOW := 0.06

@export_multiline var text: String = "":
	set(value):
		text = value
		if is_node_ready():
			_write()

@onready var _label: Label3D = $Text

func _ready() -> void:
	_write()

func _write() -> void:
	for old in _label.get_children():
		old.free()
	var words := text
	for slanted in SLANTED:
		words = words.replace(slanted, BLANK)
	_label.text = words
	var lines := text.split("\n")
	var line_height := _label.font.get_height(_label.font_size) + _label.line_spacing
	var arrows: Array[Label3D] = []
	for i in lines.size():
		if not SLANTED.has(lines[i].left(1)):
			continue
		var arrow := _label.duplicate() as Label3D
		arrow.text = "↑"
		arrow.offset.y = ARROW_LOW * _label.font_size
		var wide := _label.font.get_string_size(words.split("\n")[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _label.font_size).x
		var at := Vector2((_label.font_size - wide) / 2.0, ((lines.size() - 1) / 2.0 - i) * line_height - ARROW_LOW * _label.font_size)
		arrow.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(SLANTED[lines[i].left(1)])), Vector3(at.x, at.y, 0.0) * _label.pixel_size)
		arrows.append(arrow)
	for arrow in arrows:
		_label.add_child(arrow)
