extends Node

@export var flame: Node3D
@export var light: Light3D
@export var sway_degrees: float = 3.5
@export var flicker: float = 0.15
@export var speed: float = 1.6

var _noise := FastNoiseLite.new()
var _time := 0.0
var _rest := Basis.IDENTITY
var _energy := 1.0
var _spot := Vector3.ZERO


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.0
	_time = randf() * 100.0
	if flame:
		_rest = flame.basis
	if light:
		_energy = light.light_energy
		_spot = light.position


func _process(delta: float) -> void:
	_time += delta * speed
	if flame:
		var tilt := Vector3(_noise.get_noise_1d(_time), 0.0, _noise.get_noise_1d(_time + 500.0))
		flame.basis = _rest * Basis.from_euler(tilt * deg_to_rad(sway_degrees))
	if light:
		light.light_energy = _energy * (1.0 + flicker * _noise.get_noise_1d(_time * 3.0 + 1000.0))
		light.position = _spot + Vector3(_noise.get_noise_1d(_time * 2.0 + 1500.0), 0.0, _noise.get_noise_1d(_time * 2.0 + 2000.0)) * 0.08
