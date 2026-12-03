extends FogVolume

@export var day_night: Node3D
@export var fog_reach: float = 160.0

var _environment: Environment


func _ready() -> void:
	if day_night == null:
		return
	_environment = day_night.get_node("WorldEnvironment").environment
	_environment.volumetric_fog_enabled = true
	_environment.volumetric_fog_density = 0.0
	_environment.volumetric_fog_length = fog_reach
	_environment.volumetric_fog_sky_affect = 1.0


func _process(_delta: float) -> void:
	if _environment != null:
		(material as ShaderMaterial).set_shader_parameter("brightness", _environment.background_energy_multiplier)
