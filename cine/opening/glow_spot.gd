extends Node3D

@export var color := Color(1.0, 0.66, 0.1)
@export var strength := 1.0


func _ready() -> void:
	add_to_group(&"cine_fire")


func tone() -> Color:
	return color
