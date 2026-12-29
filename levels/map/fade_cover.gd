extends CanvasLayer

var _cover: ColorRect


func _init() -> void:
	layer = 100
	_cover = ColorRect.new()
	_cover.color = Color(0.0, 0.0, 0.0, 0.0)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func fade_through(out_time: float, in_time: float, at_black: Callable) -> Tween:
	var fade := create_tween()
	fade.tween_property(_cover, ^"color:a", 1.0, out_time)
	fade.tween_callback(at_black)
	fade.tween_property(_cover, ^"color:a", 0.0, in_time)
	return fade
