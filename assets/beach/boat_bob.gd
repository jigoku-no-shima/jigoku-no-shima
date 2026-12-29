extends Node

const RISE := 0.045
const ROLL := 0.035
const PITCH := 0.018

@export var model: Node3D

var _time := 0.0

@onready var _rest := model.transform


func _process(delta: float) -> void:
	_time += delta
	var tilt := Vector3(PITCH * sin(_time * 0.8 + 1.0), 0.0, ROLL * sin(_time * 1.1))
	model.transform = _rest * Transform3D(Basis.from_euler(tilt), Vector3.UP * RISE * sin(_time * 0.95 + 0.6))
