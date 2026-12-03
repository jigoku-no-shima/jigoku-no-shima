## Hovers its model above where it is attached, bobbing gently and spinning slowly (the Halo)
extends Node3D

## Node that floats. Its own position is the resting spot, lifted by lift
@export var model: Node3D
## Metres above the attach point it floats
@export var lift: float = 0.12
## Metres it bobs up and down
@export var bob_height: float = 0.025
## Seconds for one bob up and down
@export var bob_time: float = 2.4
## Turns per second
@export var spin_speed: float = 0.12

var _time: float = 0.0
var _rest: Vector3

func _ready() -> void:
	if model != null:
		_rest = model.position

func _process(delta: float) -> void:
	if model == null:
		return
	_time += delta
	var bob := sin(_time * TAU / maxf(bob_time, 0.01)) * bob_height
	model.position = _rest + Vector3.UP * (lift + bob)
	model.rotate_y(spin_speed * TAU * delta)
