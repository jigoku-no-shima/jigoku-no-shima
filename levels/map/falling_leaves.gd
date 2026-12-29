## Leaves in the air of the forest. They come to rest on the ground and go round what is set with keep_off
extends GPUParticles3D

const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")


func _ready() -> void:
	Fall.know_ground.call_deferred(process_material as ShaderMaterial)


func keep_off(spot: Vector3, away: float) -> void:
	(process_material as ShaderMaterial).set_shader_parameter(&"keep_off", Vector4(spot.x, spot.y, spot.z, away))
