class_name AmbienceZone
extends Area3D

@export var shapes_from: Node3D
@export var only_with: Node3D
@export var uneasy: bool = false
@export_group("Background")
@export var day: AudioStream
@export var day_db: float = 0.0
@export var dusk: AudioStream
@export var dusk_db: float = 0.0
@export var night: AudioStream
@export var night_db: float = 0.0


func _ready() -> void:
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0


func contains(point: Vector3) -> bool:
	if only_with != null and not only_with.is_visible_in_tree():
		return false
	var shapes := (self if shapes_from == null else shapes_from).find_children("*", "CollisionShape3D", false, false)
	return shapes.is_empty() or shapes.any(func(area: CollisionShape3D) -> bool: return _holds(area, point))


func beds(dusk_share: float, night_share: float) -> Dictionary[AudioStream, float]:
	var found: Dictionary[AudioStream, float] = {}
	_add(found, day, day_db, 1.0 - dusk_share - night_share)
	_add(found, dusk if dusk != null else day, dusk_db if dusk != null else day_db, dusk_share)
	_add(found, night if night != null else day, night_db if night != null else day_db, night_share)
	return found


func calls() -> Array[Node]:
	return get_children().filter(func(child: Node) -> bool: return child is AmbienceCall)


func _add(found: Dictionary[AudioStream, float], bed: AudioStream, db: float, share: float) -> void:
	if bed != null and share > 0.0:
		found[bed] = found.get(bed, 0.0) + share * db_to_linear(db) ** 2.0


func _holds(area: CollisionShape3D, point: Vector3) -> bool:
	var at := (area.global_transform.affine_inverse() * point).abs()
	if area.shape is BoxShape3D:
		var half: Vector3 = area.shape.size / 2.0
		return at.x <= half.x and at.y <= half.y and at.z <= half.z
	if area.shape is CylinderShape3D:
		return at.y <= area.shape.height / 2.0 and Vector2(at.x, at.z).length() <= area.shape.radius
	return false
