extends Node3D

signal changed

const WISPS := 14
const FLAMES: Array[Vector4] = [
	Vector4(0.0, 0.1, 5.0, 9.6),
	Vector4(-4.5, 8.5, 2.5, 5.2),
	Vector4(-2.3, 8.5, 2.6, 6.4),
	Vector4(0.0, 8.5, 3.4, 9.0),
	Vector4(2.3, 8.5, 2.6, 6.4),
	Vector4(4.5, 8.5, 2.5, 5.2),
	Vector4(-6.6, 9.0, 2.2, 5.0),
	Vector4(6.6, 9.0, 2.2, 5.0),
	Vector4(-4.6, 0.2, 2.6, 4.2),
	Vector4(4.6, 0.2, 2.6, 4.2),
]

@export_range(0.0, 1.0) var lit := 0.0:
	set(value):
		lit = value
		if is_node_ready():
			_apply()
			changed.emit()
@export var beam_height := 34.0

var _time := 0.0

@onready var _flames: MultiMeshInstance3D = $Flames
@onready var _wisps: MultiMeshInstance3D = $Wisps
@onready var _lights: Array[GeometryInstance3D] = [$Flames, $Wisps, $Beam, $Halo]


func _ready() -> void:
	_flames.multimesh = _flames.multimesh.duplicate()
	_flames.multimesh.instance_count = FLAMES.size()
	for i in FLAMES.size():
		var spot := FLAMES[i]
		var size := Basis.from_scale(Vector3(spot.z, spot.w, spot.z))
		_flames.multimesh.set_instance_transform(i, Transform3D(size, Vector3(spot.x, spot.y, 0.0)))
	_wisps.multimesh = _wisps.multimesh.duplicate()
	_wisps.multimesh.instance_count = WISPS
	for i in WISPS:
		_wisps.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	$Beam.set_instance_shader_parameter(&"height", beam_height)
	_apply()


func seek(t: float) -> void:
	_time = t
	_apply()


func power() -> float:
	var flicker := 0.93 + 0.05 * sin(_time * 7.3 + position.x) + 0.04 * sin(_time * 12.9 + position.z)
	return (smoothstep(0.0, 0.7, lit) + 0.9 * sin(PI * lit)) * flicker


func _apply() -> void:
	var now := power()
	for light in _lights:
		light.visible = lit > 0.0
		light.set_instance_shader_parameter(&"strength", now)
	for light in _lights.slice(0, 3):
		light.set_instance_shader_parameter(&"clock", _time)
