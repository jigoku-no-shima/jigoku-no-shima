extends Node3D

const DAY_SKY := 0.8
const NIGHT_SKY := 0.35
const DAY_REACH := 0.4

@export var day_energy: float = 0.5
@export var night_energy: float = 2.6
@export var always_dark: bool = false

@onready var _light: OmniLight3D = $Light
@onready var _glow: MeshInstance3D = $Glow
@onready var _reach: float = _light.omni_range
@onready var _flame: Node3D = get_node_or_null(^"Flame1")

var _time := randf() * TAU
var _night := -1.0


func _process(delta: float) -> void:
	_time += delta
	var air := get_world_3d().environment
	var night := 0.0 if air == null else clampf(inverse_lerp(DAY_SKY, NIGHT_SKY, air.background_energy_multiplier), 0.0, 1.0)
	if always_dark:
		night = 1.0
	_light.light_energy = lerpf(day_energy, night_energy, night) * (1.0 + 0.07 * sin(_time * 9.0) + 0.05 * sin(_time * 23.0)) * (1.0 - (_flame.blown * 0.6 if _flame != null else 0.0))
	if night == _night:
		return
	_night = night
	_light.omni_range = _reach * lerpf(DAY_REACH, 1.0, night)
	_glow.visible = night > 0.0
	_glow.set_instance_shader_parameter(&"night", night)
