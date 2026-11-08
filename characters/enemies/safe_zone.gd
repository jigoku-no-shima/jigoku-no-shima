extends Area3D

const GROUP := &"safe_zone"

func _ready() -> void:
	add_to_group(GROUP)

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

static func covers(tree: SceneTree, point: Vector3) -> bool:
	for zone in tree.get_nodes_in_group(GROUP):
		if zone.call(&"contains", point):
			return true
	return false
