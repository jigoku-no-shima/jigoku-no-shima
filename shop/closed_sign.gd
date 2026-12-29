extends Node3D

@export var until: StringName


func _ready() -> void:
	Missions.changed.connect(_show)
	_show()


func _show() -> void:
	visible = not Missions.is_done(until)
