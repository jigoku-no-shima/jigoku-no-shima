extends OmniLight3D

const AMOUNT := 0.22
const SPEED := 2.4

var _noise := FastNoiseLite.new()
var _time := randf() * 100.0
var _color := light_color


func _ready() -> void:
	_noise.frequency = 1.0
	_color = light_color


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta * SPEED
	light_color = _color * (1.0 - AMOUNT * (0.5 + _noise.get_noise_1d(_time)))
