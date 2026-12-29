extends Node

const TILT := 0.55

@export var flame: Node3D
@export var light: Light3D
@export var reach := Vector3(0.16, 0.09, 0.12)
@export var speed: float = 0.55
@export var flicker: float = 0.15

var _time := 0.0
var _rest := Transform3D.IDENTITY
var _light_rest := Vector3.ZERO
var _energy := 1.0

func _ready() -> void:
	_time = randf() * 100.0
	_rest = flame.transform
	_light_rest = light.position
	_energy = light.light_energy

func _process(delta: float) -> void:
	_time += delta * speed
	var swing := Vector3(sin(_time * 1.7) + 0.4 * sin(_time * 3.1 + 1.0), sin(_time * 2.6 + 2.0), cos(_time * 1.3) + 0.4 * cos(_time * 2.7))
	var pace := Vector3(cos(_time * 1.7), 0.0, -sin(_time * 1.3))
	flame.transform = Transform3D(Basis.from_euler(Vector3(pace.z, 0.0, -pace.x) * TILT * reach.x) * _rest.basis, _rest.origin + swing * reach)
	light.position = _light_rest + swing * reach
	light.light_energy = _energy * (1.0 + flicker * sin(_time * 5.3) * sin(_time * 3.7))
