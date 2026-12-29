extends Node

const PARTS: Array[StringName] = [&"sun_way", &"moon_way", &"air_top", &"air_low", &"air_glow", &"sun_look", &"moon_look", &"cloud_lit", &"cloud_dark", &"mood_top", &"mood_low", &"cloud_drift", &"stars"]
const EVERY := 0.1

@export var looks: Array[ShaderMaterial] = []

var _wait: float = 0.0
var _sky: Material


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_match()


func _match() -> void:
	var camera := get_viewport().get_camera_3d()
	var air := camera.get_world_3d().environment if camera != null else null
	if air == null or air.sky == null:
		return
	var painted := air.sky.sky_material as ShaderMaterial
	var plain := air.sky.sky_material as ProceduralSkyMaterial
	for look in looks:
		look.set_shader_parameter(&"air_energy", air.background_energy_multiplier)
		if painted != null:
			for part in PARTS:
				var value: Variant = painted.get_shader_parameter(part)
				if value != null:
					look.set_shader_parameter(part, value)
			if _sky != painted:
				var clouds: Variant = painted.get_shader_parameter(&"clouds")
				look.set_shader_parameter(&"clouds", clouds)
				look.set_shader_parameter(&"has_clouds", clouds != null)
		elif plain != null:
			look.set_shader_parameter(&"air_top", _linear(plain.sky_top_color))
			look.set_shader_parameter(&"air_low", _linear(plain.sky_horizon_color))
	_sky = air.sky.sky_material


func _linear(color: Color) -> Vector3:
	var light := color.srgb_to_linear()
	return Vector3(light.r, light.g, light.b)
