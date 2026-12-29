extends Node

@export var day_night: Node3D
@export var lamps: Array[ShaderMaterial] = []
@export_range(0.0, 1.0) var bright_sky: float = 0.8
@export_range(0.0, 1.0) var dark_sky: float = 0.35
@export var fade_time: float = 3.0
@export var lamp_energy: float = 1.3

var _lit := -1.0


func _process(delta: float) -> void:
	var sky: float = day_night.environment.background_energy_multiplier
	var target := clampf(inverse_lerp(bright_sky, dark_sky, sky), 0.0, 1.0)
	if target == _lit:
		return
	_lit = target if _lit < 0.0 else move_toward(_lit, target, delta / fade_time)
	for lamp in lamps:
		lamp.set_shader_parameter(&"lit", _lit)
	for light: OmniLight3D in get_tree().get_nodes_in_group(&"night_lamp"):
		light.visible = _lit > 0.0
		light.light_energy = _lit * lamp_energy
