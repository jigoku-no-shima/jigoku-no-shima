extends StaticBody3D

const SEEN_WITHIN := 32.0
const ROOM := 1.7
const HEIGHT := 2.2
const LONGEST_SHADOW := 14.0
const AWAY_SECONDS := 0.3
const CLEAR_OF_PLAYER := 3.0

@export var spots: Node3D
@export var sun: DirectionalLight3D

var _at := 0
var _seen := false
var _away := 0.0


func _ready() -> void:
	process_priority = 1000
	Save.register("odd_scarecrow", self)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _at + 1 >= spots.get_child_count():
		return
	if _in_view(camera, global_position):
		_away = 0.0
		_seen = _seen or _is_seen(camera)
		return
	_away += delta
	var next := (spots.get_child(_at + 1) as Node3D).global_position
	if not _seen or _away < AWAY_SECONDS or _in_view(camera, next) or _is_close(next):
		return
	_stand(_at + 1)
	_face(camera.global_position)
	_seen = false


func _is_seen(camera: Camera3D) -> bool:
	var head := global_position + Vector3.UP * HEIGHT * 0.7
	return camera.global_position.distance_to(head) < SEEN_WITHIN and camera.is_position_in_frustum(head)


func _is_close(spot: Vector3) -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and player.global_position.distance_to(spot) < CLEAR_OF_PLAYER


func _in_view(camera: Camera3D, foot: Vector3) -> bool:
	var ray := -sun.global_basis.z
	var shadow := Vector3(ray.x, 0.0, ray.z) * HEIGHT / maxf(-ray.y, 0.01)
	shadow = shadow.limit_length(LONGEST_SHADOW)
	var planes := camera.get_frustum()
	if _touches(planes, foot + Vector3.UP * HEIGHT * 0.5):
		return true
	var steps := ceili(shadow.length() / ROOM)
	for i in range(1, steps + 1):
		if _touches(planes, foot + shadow * i / steps):
			return true
	return false


func _touches(planes: Array[Plane], middle: Vector3) -> bool:
	return planes.all(func(plane: Plane) -> bool: return plane.distance_to(middle) < ROOM)


func _stand(index: int) -> void:
	_at = index
	global_position = (spots.get_child(index) as Node3D).global_position


func _face(target: Vector3) -> void:
	var toward := target - global_position
	rotation.y = atan2(toward.x, toward.z)


func save_state() -> Dictionary:
	return {"spot": _at, "turn": rotation.y}


func load_state(data: Dictionary) -> void:
	_stand(clampi(int(data.get("spot", 0)), 0, spots.get_child_count() - 1))
	if data.has("turn"):
		rotation.y = float(data["turn"])
