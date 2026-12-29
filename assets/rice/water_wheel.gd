extends StaticBody3D

@export var turning: bool = false:
	set(value):
		turning = value
		if not turning:
			_pace = 0.0
@export var speed: float = 0.55

var _pace: float = 0.0

@onready var _wheel: Node3D = $Model/wheel
@onready var _creak: AudioStreamPlayer3D = $Creak


func _process(delta: float) -> void:
	_pace = move_toward(_pace, speed if turning else 0.0, delta * 0.4)
	_creak.set(&"on", _pace > 0.0)
	_wheel.rotate_z(_pace * delta)


## A wave hits the paddles: a quick turn that calms down to the usual pace
func kick(pace: float) -> void:
	turning = true
	_pace = pace
