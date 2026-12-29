## Dark brush stroke behind a line of words, as wide as the words
extends Control

@export var words: Label
@export var left := 12.0
@export var right := 10.0
@export var tall := 25.0
## Paint filling the stroke. 0 leaves plain dark ink
@export var fill := 0.0
@export var paint := Color.BLACK

func _ready() -> void:
	StatBar.dress(self, size, paint)
	words.draw.connect(queue_redraw)

func _draw() -> void:
	if words.text.is_empty():
		return
	var font := words.get_theme_font(&"font")
	var wide := minf(font.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size(&"font_size")).x, words.size.x)
	var start := words.size.x - wide if words.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	if words.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		start = (words.size.x - wide) / 2.0
	if words != get_parent():
		start += words.position.x - (get_parent() as Control).position.x
	var middle := (get_parent() as Control).size.y / 2.0
	var box := Vector2(wide + left + right, tall)
	set_instance_shader_parameter(&"box", box)
	StatBar.draw_ink(self, Rect2(Vector2(start - left, middle - tall / 2.0), box), fill, 0.0, 0.0, 1.0)
