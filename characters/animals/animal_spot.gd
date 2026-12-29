class_name AnimalSpot
extends Marker3D

const WAKE_DISTANCE := 50.0
const SLEEP_DISTANCE := 58.0
const FAR_ENOUGH := 35.0
const VIEW_MARGIN := 1.0
const RUN_SPEED := 4.0
const NIGHT_PHASE := 2
const BEACH_ABOVE_SEA := 0.2
const PLACE_TRIES := 12
const PLACE_GAP := 0.7
const ESCAPE_ANGLES: Array[float] = [0.0, 0.4, -0.4, 0.8, -0.8]
const ESCAPE_LOOK := 25.0

@export var animal: PackedScene
@export_range(1, 8) var count: int = 4
@export var radius: float = 3.0
@export var flock: bool = false
@export var day_only: bool = false
@export var return_time: float = 40.0
@export_range(0.0, 1.0) var chance: float = 1.0

@export_group("Fright")
@export var walk_fright: float = 3.5
@export var run_fright: float = 6.0
@export var fight_fright: float = 10.0

var _animals: Array[Animal] = []
var _away: float = 0.0
var _fresh: bool = true
var _absent: bool = false

@onready var _check: Timer = $Check
@onready var _terrain: Terrain3D = _neighbor(^"Terrain3D") as Terrain3D
@onready var _sea: Node3D = _neighbor(^"Sea") as Node3D
@onready var _day_night: Node = _neighbor(^"DayNight")


func _ready() -> void:
	_check.timeout.connect(_look_around)


func animals() -> Array[Animal]:
	return _animals


## Wakes the animals for a scene that plays while the game is paused. Ends with back_to_rest
func perform() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_check.stop()
	if _animals.is_empty():
		_wake()
	elif _animals.all(func(each: Animal) -> bool: return each.gone):
		_settle()


func startle(from: Vector3) -> void:
	for each in _animals:
		each.scare(from, Vector3.ZERO)


func back_to_rest() -> void:
	_sleep()
	_fresh = true
	_check.start()
	process_mode = PROCESS_MODE_INHERIT


func ground_height(at: Vector3) -> float:
	return _terrain.data.get_surface_height(at) if _terrain != null else global_position.y


func ground_normal(at: Vector3) -> Vector3:
	var normal := _terrain.data.get_normal(at) if _terrain != null else Vector3.UP
	return normal if normal.is_finite() else Vector3.UP


func is_dry(at: Vector3) -> bool:
	var height := ground_height(at)
	return not is_nan(height) and (_sea == null or height > _sea.global_position.y + BEACH_ABOVE_SEA)


func is_inside(at: Vector3) -> bool:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length() <= radius


func is_clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


func free_perch() -> Marker3D:
	var free := _perches().filter(func(perch: Marker3D) -> bool:
		return not _animals.any(func(each: Animal) -> bool: return each.perch == perch))
	return free.pick_random() if not free.is_empty() else null


func escape_yaw(at: Vector3, from: Vector3) -> float:
	var away := atan2(from.x - at.x, from.z - at.z)
	var best := away
	var lowest := INF
	for angle in ESCAPE_ANGLES:
		var height := ground_height(at + Basis(Vector3.UP, away + angle) * Vector3.FORWARD * ESCAPE_LOOK)
		var cost := (0.0 if is_nan(height) else height) + absf(angle) * 3.0
		if cost < lowest:
			lowest = cost
			best = away + angle
	return best


func _neighbor(path: NodePath) -> Node:
	return owner.get_node_or_null(path) if owner != null else null


func _perches() -> Array[Marker3D]:
	var perches: Array[Marker3D] = []
	for child in get_children():
		if child is Marker3D:
			perches.append(child)
	return perches


func _look_around() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	_away = maxf(_away - _check.wait_time, 0.0)
	var distance := global_position.distance_to(player.global_position)
	if _animals.is_empty():
		if distance > SLEEP_DISTANCE:
			_absent = false
		elif not _absent and distance < WAKE_DISTANCE and _may_come(distance):
			_absent = randf() >= chance
			if not _absent:
				_wake()
	elif distance > SLEEP_DISTANCE and not _animals.any(func(each: Animal) -> bool: return each.is_busy()):
		_sleep()
	elif _animals.all(func(each: Animal) -> bool: return each.gone):
		if _may_come(distance):
			_away = return_time
			if randf() < chance:
				_settle()
	elif day_only and _is_night():
		for each in _animals:
			each.leave()
	else:
		_scare_near(player)
	_fresh = false


func _may_come(distance: float) -> bool:
	if _away > 0.0 or (day_only and _is_night()):
		return false
	return _fresh or (_animals.is_empty() and distance > FAR_ENOUGH) or (distance > run_fright + radius and _is_unseen())


func _is_night() -> bool:
	return _day_night != null and _day_night.get(&"phase") == NIGHT_PHASE


func _is_unseen() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	return _is_out_of_view(camera, global_position, radius + VIEW_MARGIN) \
		and _perches().all(func(perch: Marker3D) -> bool: return _is_out_of_view(camera, perch.global_position, VIEW_MARGIN))


func _is_out_of_view(camera: Camera3D, at: Vector3, reach: float) -> bool:
	return camera.get_frustum().any(func(plane: Plane) -> bool: return plane.distance_to(at) > reach)


func _wake() -> void:
	for i in count:
		var made := animal.instantiate() as Animal
		made.spot = self
		_animals.append(made)
		add_child(made)
	_settle()


func _sleep() -> void:
	for each in _animals:
		each.queue_free()
	_animals.clear()


func _settle() -> void:
	var taken: Array[Vector3] = []
	for each in _animals:
		each.perch = free_perch()
		var home := each.perch.global_transform if each.perch != null else _ground_home(taken)
		taken.append(home.origin)
		each.settle(home)


func _ground_home(taken: Array[Vector3]) -> Transform3D:
	var home := global_position
	for i in PLACE_TRIES:
		var at := global_position + Basis(Vector3.UP, randf() * TAU) * Vector3.FORWARD * radius * sqrt(randf())
		at.y = ground_height(at)
		if is_dry(at) and is_clear(at + Vector3.UP * 3.0, at + Vector3.UP * 0.1) \
				and not taken.any(func(other: Vector3) -> bool: return other.distance_to(at) < PLACE_GAP):
			home = at
			break
	return Transform3D(Basis(Vector3.UP, randf() * TAU), home)


func _scare_near(player: Node3D) -> void:
	var body := player as CharacterBody3D
	var motion := body.velocity if body != null else Vector3.ZERO
	var fright := _fright(player, motion)
	var from := player.global_position
	var near := _animals.filter(func(each: Animal) -> bool: return each.global_position.distance_to(from) < fright)
	if near.is_empty():
		return
	_away = return_time
	if flock:
		near = _animals
	for each: Animal in near:
		each.scare(from, motion)


func _fright(player: Node3D, motion: Vector3) -> float:
	var hero := player as Player
	if hero != null and hero.state_machine.current_state != null and hero.state_machine.current_state.name == &"Attack":
		return fight_fright
	return run_fright if motion.length() > RUN_SPEED else walk_fright
