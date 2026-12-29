extends Control

const MARK := preload("res://ui/travel/travel_mark.tscn")
const TravelMark := preload("res://ui/travel/travel_mark.gd")
const PAINTED := Vector2(580, 410)
const MAP_SCALE := 1.04
const MAP_FLAT := 0.66
const MAP_RISE := 0.72
const MAP_ORIGIN := Vector2(-21.0, -61.0)
const SEA := 0.543
const GATE_MIDDLE := Vector2(0, -16)
const MAX_CLOUDS := 5
const CLOUD := Rect2(0, 0, 80, 40)
const CLOUDS := {
	&"village": Rect2(0, 0, 90, 42),
	&"forest": Rect2(0, -20, 110, 90),
	&"pass": Rect2(0, 0, 116, 44),
	&"cave": Rect2(0, 6, 86, 46),
	&"summit_path": Rect2(24, -8, 158, 82),
}

@onready var paint: ShaderMaterial = $Painting.material
@onready var marks: Control = $Marks


static func map_point(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z * MAP_FLAT - (at.y - SEA) * MAP_RISE) - MAP_ORIGIN) * MAP_SCALE


static func cloud_at(shrine: Node3D) -> Vector4:
	var at := map_point(shrine.global_position)
	var area: Rect2 = CLOUDS.get(shrine.shrine_id, CLOUD)
	return Vector4(at.x + area.position.x, at.y + area.position.y, area.size.x, area.size.y)


func spot(at: Vector3) -> Vector2:
	return map_point(at) * size / PAINTED


func add_mark(shrine: Node3D, kind: TravelMark.Kind, label: String) -> TravelMark:
	var mark: TravelMark = MARK.instantiate()
	marks.add_child(mark)
	mark.setup(shrine, kind, label, spot(shrine.global_position))
	return mark


func show_clouds(clouds: PackedVector4Array) -> void:
	paint.set_shader_parameter(&"cloud_count", clouds.size())
	clouds.resize(MAX_CLOUDS)
	paint.set_shader_parameter(&"clouds", clouds)


func burn_clouds(burns: PackedFloat32Array) -> void:
	burns.resize(MAX_CLOUDS)
	paint.set_shader_parameter(&"burns", burns)
