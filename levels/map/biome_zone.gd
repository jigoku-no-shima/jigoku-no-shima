## Box-shaped area that plays a music track while the player is inside.
## Uses its BoxShape3D children for bounds, so it needs no collision layers.
class_name BiomeZone
extends Area3D

@export var music: AudioStream
@export var volume_db: float = 0.0

func _ready() -> void:
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0

func contains(point: Vector3) -> bool:
	for child in get_children():
		var area := child as CollisionShape3D
		if area == null or not area.shape is BoxShape3D:
			continue
		var local := area.global_transform.affine_inverse() * point
		var half := (area.shape as BoxShape3D).size * 0.5
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return true
	return false
