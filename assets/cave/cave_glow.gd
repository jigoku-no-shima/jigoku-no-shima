extends Node3D

@export var glow_energy: float = 2.0


func _ready() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(i) as BaseMaterial3D
			if material != null and material.emission_enabled:
				material.emission_energy_multiplier = glow_energy
