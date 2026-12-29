extends Node3D

@export_range(1.0, 8.0) var fall: float = 6.0
@export_range(1.6, 12.0) var period: float = 3.4


func _ready() -> void:
	var water := $Model/cave_drip as MeshInstance3D
	water.set_instance_shader_parameter(&"fall", fall)
	water.set_instance_shader_parameter(&"period", period)
