extends Node3D

var strength := 0.0
var color := Color.WHITE


func _ready() -> void:
	add_to_group(&"cine_fire")


func tone() -> Color:
	return color
