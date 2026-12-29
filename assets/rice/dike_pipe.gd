extends StaticBody3D

const START_SECONDS := 1.1
const LENGTH := 5.0

var running := false:
	set(value):
		running = value
		($Water as Node3D).visible = value
		_grow(1.0)


func start() -> void:
	running = true
	_grow(0.0)
	create_tween().tween_method(_grow, 0.0, 1.0, START_SECONDS)


func _grow(amount: float) -> void:
	($Water/Stream as GeometryInstance3D).set_instance_shader_parameter(&"front", amount * LENGTH)
