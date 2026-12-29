extends Node

const STROKE := preload("res://menu/ink_stroke.gdshader")
const EDGE := preload("res://menu/ink_edge.gdshader")
const PAD := 32.0
const BOX_COLOR := Color(0.047, 0.047, 0.059)
const FAINT := 0.5
const LIGHT_TIME := 0.25
const INK := ^"MenuInk"
const REST := ^"MenuRest"
const REST_PAINT := Color(0.13, 0.19, 0.25)
const REST_INSET := 3.0
const REST_SMALLEST := 30.0
const REST_DISABLED := 0.45
const SLIDER_TALL := 15.0
const SLIDER_PAINT := Color(0.36, 0.52, 0.64)
const LIGHTING := &"lighting"
const STATES: Dictionary[BaseButton.DrawMode, StringName] = {
	BaseButton.DRAW_NORMAL: &"normal",
	BaseButton.DRAW_PRESSED: &"pressed",
	BaseButton.DRAW_HOVER: &"hover",
	BaseButton.DRAW_DISABLED: &"disabled",
	BaseButton.DRAW_HOVER_PRESSED: &"hover_pressed",
}

var _stroke := ShaderMaterial.new()
var _edge := ShaderMaterial.new()


func _enter_tree() -> void:
	_stroke.shader = STROKE
	_edge.shader = EDGE
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Button:
		if not node.draw.is_connected(_on_button_drawn):
			node.draw.connect(_on_button_drawn.bind(node))
	elif node is HSlider:
		if not node.draw.is_connected(_on_slider_drawn):
			node.draw.connect(_on_slider_drawn.bind(node))
	elif node is AcceptDialog:
		node.transparent_bg = true
	elif node is PanelContainer or node is Panel:
		if not node.draw.is_connected(_on_panel_drawn):
			node.draw.connect(_on_panel_drawn.bind(node))


func _on_button_drawn(button: Button) -> void:
	var focused := button.has_focus(true)
	var lit := focused and _is_white(button, &"focus")
	if not lit and not _is_white(button, STATES[button.get_draw_mode()]):
		_hide_ink(button)
		_show_rest(button)
		return
	_hide_rest(button)
	var ink := _ink(button, _stroke, Color.WHITE, Rect2(Vector2.ZERO, button.size))
	var burns := not button.toggle_mode or focused or button.is_hovered()
	if not burns:
		_put_out(ink)
	elif not ink.visible or ink.get_instance_shader_parameter(&"fire") == 0.0:
		_put_out(ink)
		ink.set_instance_shader_parameter(&"fire", 0.01)
		var lighting := ink.create_tween()
		lighting.tween_property(ink, ^"instance_shader_parameters/fire", 1.0, LIGHT_TIME)
		ink.set_meta(LIGHTING, lighting)
	ink.show()


## A plain button at rest sits on a dark brush stroke
func _show_rest(button: Button) -> void:
	if button.theme_type_variation != &"" or button.button_pressed or button is MissionRow or button.size.y < REST_SMALLEST or button.text == "" or not button.get_theme_stylebox(&"normal") is StyleBoxEmpty:
		_hide_rest(button)
		return
	var rest := button.get_node_or_null(REST) as Node2D
	if rest == null:
		rest = Node2D.new()
		rest.name = String(REST)
		rest.show_behind_parent = true
		StatBar.dress(rest, button.size, REST_PAINT)
		rest.draw.connect(_draw_rest.bind(rest, button))
		button.add_child(rest, false, Node.INTERNAL_MODE_BACK)
	rest.modulate.a = REST_DISABLED if button.disabled else 1.0
	rest.set_instance_shader_parameter(&"box", button.size - Vector2(0, REST_INSET * 2.0))
	rest.queue_redraw()
	rest.show()


func _hide_rest(button: Button) -> void:
	if button.has_node(REST):
		(button.get_node(REST) as Node2D).hide()


func _draw_rest(rest: Node2D, button: Button) -> void:
	StatBar.draw_ink(rest, Rect2(Vector2(0, REST_INSET), button.size - Vector2(0, REST_INSET * 2.0)), 1.0, 0.0, 0.0, 1.0)


## Sliders are brush bars like health: filled up to the grabber, burning while chosen
func _on_slider_drawn(slider: HSlider) -> void:
	var bar := slider.get_node_or_null(REST) as Node2D
	if bar == null:
		bar = Node2D.new()
		bar.name = String(REST)
		bar.show_behind_parent = true
		StatBar.dress(bar, Vector2(slider.size.x, SLIDER_TALL), SLIDER_PAINT)
		bar.draw.connect(_draw_slider.bind(bar, slider))
		slider.add_child(bar, false, Node.INTERNAL_MODE_BACK)
	bar.set_instance_shader_parameter(&"box", Vector2(slider.size.x, SLIDER_TALL))
	bar.set_instance_shader_parameter(&"fire", 1.0 if slider.has_focus() else 0.0)
	bar.queue_redraw()


func _draw_slider(bar: Node2D, slider: HSlider) -> void:
	StatBar.draw_ink(bar, Rect2(Vector2(0, (slider.size.y - SLIDER_TALL) / 2.0), Vector2(slider.size.x, SLIDER_TALL)), slider.ratio, 0.0, 0.0, 1.0)


func _put_out(ink: Node2D) -> void:
	if ink.has_meta(LIGHTING):
		(ink.get_meta(LIGHTING) as Tween).kill()
	ink.set_instance_shader_parameter(&"fire", 0.0)


func _on_panel_drawn(panel: Control) -> void:
	var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	if box == null or box.bg_color.a < FAINT or not Color(box.bg_color, 1.0).is_equal_approx(BOX_COLOR):
		_hide_ink(panel)
		return
	var drawn := Rect2(Vector2.ZERO, panel.size).grow_individual(box.expand_margin_left, box.expand_margin_top, box.expand_margin_right, box.expand_margin_bottom)
	_ink(panel, _edge, box.bg_color, drawn).show()


func _is_white(button: Button, state: StringName) -> bool:
	var box := button.get_theme_stylebox(state) as StyleBoxFlat
	return box != null and box.draw_center and box.bg_color == Color.WHITE


func _hide_ink(control: Control) -> void:
	if control.has_node(INK):
		(control.get_node(INK) as Node2D).hide()


func _ink(control: Control, look: ShaderMaterial, color: Color, box: Rect2) -> Node2D:
	var ink := control.get_node_or_null(INK) as Node2D
	if ink == null:
		ink = Node2D.new()
		ink.name = String(INK)
		ink.material = look
		ink.show_behind_parent = true
		ink.visible = false
		ink.draw.connect(_draw_ink.bind(ink))
		control.add_child(ink, false, Node.INTERNAL_MODE_BACK)
	ink.self_modulate = color
	ink.set_instance_shader_parameter(&"box", box.size)
	ink.position = box.position
	ink.queue_redraw()
	return ink


func _draw_ink(ink: Node2D) -> void:
	var box: Vector2 = ink.get_instance_shader_parameter(&"box")
	ink.draw_rect(Rect2(Vector2.ZERO, box).grow(PAD), Color.WHITE)
