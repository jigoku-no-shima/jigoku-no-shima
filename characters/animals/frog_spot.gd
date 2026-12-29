extends AnimalSpot

const SHALLOW := 0.1
const SITS_IN := 0.1
const DEEP := 0.35
const COVER_REACH := 0.95

@export var water: float = 0.0
@export var cover: Node3D

var _plants: Array[Node] = []


func surface(at: Vector3) -> float:
	return maxf(ground_height(at), _level(at) - (SITS_IN if cover != null else 0.0))


func can_vanish(at: Vector3) -> bool:
	if cover == null:
		return is_wet(at)
	return is_covered(at) or ground_height(at) < _level(at) - DEEP


func is_covered(at: Vector3) -> bool:
	if cover != null and _plants.is_empty():
		_plants = cover.find_children("Rice*", "Node3D", true, false)
	return _plants.any(func(plant: Node3D) -> bool:
		return plant.is_visible_in_tree() and Vector2(plant.global_position.x - at.x, plant.global_position.z - at.z).length() < COVER_REACH)


func is_wet(at: Vector3) -> bool:
	return ground_height(at) < _level(at) - SHALLOW


func is_dry(at: Vector3) -> bool:
	return super(at) and not is_wet(at)


func _level(at: Vector3) -> float:
	var fresh := get_tree().get_first_node_in_group(&"fresh_water") if owner != null else null
	return fresh.level_at(at) if fresh != null else global_position.y + water
