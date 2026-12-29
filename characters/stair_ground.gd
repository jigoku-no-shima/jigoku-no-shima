class_name StairGround

const STAIRS := &"stairs"
const TREADS := 1 << 13


## What is seen under a foot: on a flight of stairs its tread, not the smooth ramp that carries the body
static func under(space: PhysicsDirectSpaceState3D, at: Vector3, base: float, reach: float, skip: Array[RID]) -> Dictionary:
	var hit := _down(space, at, base, reach, 1, skip)
	if hit.is_empty() or not is_ramp(hit):
		return hit
	var tread := _down(space, at, base, reach, TREADS, skip)
	var others := skip.duplicate()
	others.append(hit["rid"])
	var beside := _down(space, at, base, reach, 1, others)
	var seen := beside if tread.is_empty() or (not beside.is_empty() and beside["position"].y > tread["position"].y) else tread
	if seen.is_empty():
		seen = hit
	seen["stairs"] = true
	return seen


static func is_ramp(hit: Dictionary) -> bool:
	var body := hit["collider"] as CollisionObject3D
	if body == null or body.get_shape_owners().is_empty():
		return false
	var owner_node := body.shape_owner_get_owner(body.shape_find_owner(hit["shape"])) as Node
	return owner_node != null and owner_node.is_in_group(STAIRS)


static func _down(space: PhysicsDirectSpaceState3D, at: Vector3, base: float, reach: float, mask: int, skip: Array[RID]) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, base + reach, at.z), Vector3(at.x, base - reach, at.z), mask, skip))
