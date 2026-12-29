extends StaticBody3D

const Act := preload("res://levels/map/secrets/act.gd")
const EARTH := preload("res://assets/secrets/dug_earth.tres")
const GROUP := &"dig_spot"
const Dirt := preload("res://levels/map/secrets/dirt.gd")
const STAND_OFF := 0.72
const HEAP_OFF := 1.62
const HEAP_ASIDE := 0.32
const BODY := 0.3
const SCOOPS := 6
const CLODS := 5
const THROW_SECONDS := 0.42
const DENT := 0.75
const WAITING := 0.62
const FLIGHT := 0.26
const LEAP := 0.62
const BOUNCE := 0.1
const LID_AFTER := 0.32
const BACK_AWAY := 0.42
const SHUT_SECONDS := 0.4
const GOLD_LIGHT := 1.3
const NEAREST := 8.0
const OUT_OF_SIGHT := 90.0
const EDGE := 2.5

@export var save_id: String = ""
@export var painting: StringName = &""
@export var chest: StaticBody3D
@export var terrain: Node3D
@export var left_first: bool = false
@export var interact_prompt: String = "Press {key} to dig"
@export_group("Sounds")
@export var kneel_sound: AudioStream
@export var scoop_sound: AudioStream
@export var wood_sound: AudioStream
@export var heave_sound: AudioStream
@export var burst_sound: AudioStream
@export var land_sound: AudioStream

@onready var _earth: MeshInstance3D = $Earth
@onready var _heap: Node3D = $Heap
@onready var _light: OmniLight3D = $Light
@onready var _mound: StaticBody3D = $Mound
@onready var _heap_body: StaticBody3D = $HeapBody

var _dug := false
var _shown := false
var _ground_ready := false
var _act: Act
var _look: ShaderMaterial
var _up: Vector3
var _yaw := 0.0
var _chest_layer: int
var _tween: Tween
var _heap_spot: Vector3


func _ready() -> void:
	_up = chest.position
	_yaw = chest.global_rotation.y
	_chest_layer = chest.collision_layer
	_look = EARTH.duplicate()
	_earth.material_override = _look
	_earth.custom_aabb = AABB(Vector3(-1.7, -1.2, -1.7), Vector3(3.4, 2.4, 3.4))
	_earth.hide()
	_heap.hide()
	_heap.scale = Vector3.ONE * 0.05
	_bury()
	Save.register(save_id, self)
	_fit_ground.call_deferred()


func _process(_delta: float) -> void:
	if Inventory.has(painting) and _is_unseen():
		_appear()


func _is_unseen() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var away := camera.global_position.distance_to(global_position)
	if away < NEAREST:
		return false
	if away > OUT_OF_SIGHT:
		return true
	for corner: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if camera.is_position_in_frustum(global_position + corner * EDGE):
			return false
	return true


func _appear() -> void:
	if _shown:
		return
	_shown = true
	set_process(false)
	add_to_group(GROUP)
	_earth.show()
	($Mound/Dome as CollisionShape3D).set_deferred(&"disabled", false)
	if _ground_ready:
		_lower_ground()


func is_interactable() -> bool:
	return _shown and not _dug and _act == null and Inventory.has(painting)


func start_dialogue(player: Player) -> void:
	_face(_free_side(player))
	var away := Vector3(sin(_yaw), 0.0, cos(_yaw))
	_act = Act.start(self, player, &"dig_left" if left_first else &"dig", global_position + away * STAND_OFF, -away, 68.0, 1.6, 0.86, Vector3(0.0, 0.3, -0.34))
	_act.spare()
	_heap.global_position = _on_ground(global_position + away * HEAP_OFF - _act.shot_side() * HEAP_ASIDE)
	_heap_spot = _heap.position
	_act.at(&"kneel", _kneel)
	for i in SCOOPS:
		_act.at(StringName("scoop_%d" % (i + 1)), _scoop.bind(i))
		_act.after(StringName("scoop_%d" % (i + 1)), 0.07, _throw.bind(i))
	_act.at(&"wood", _hit_wood)
	_act.at(&"heave", _heave)
	_act.at(&"burst", _burst)
	_act.ended.connect(_on_ended)


func _kneel() -> void:
	Act.sound(self, kneel_sound, _act.player.global_position)
	Dirt.puff(self, _act.player.global_position + _act.forward() * 0.15, 0.2, 0.5)
	_act.kick(0.18)


func _scoop(i: int) -> void:
	Act.sound(self, scoop_sound, global_position, 1.0 + 0.04 * i)
	_shape(&"dig", (i + 1.0) / SCOOPS, 0.14)
	Dirt.puff(self, global_position + Vector3.UP * 0.05, 0.12, 0.45 + 0.04 * i, Dirt.EARTH, 0.22)
	_act.kick(0.12 + 0.02 * i)
	if i == 2:
		chest.position = _up + Vector3.DOWN * WAITING
		chest.show()


func _throw(i: int) -> void:
	var side := 1.0 if (i % 2 == 0) != left_first else -1.0
	var right := _act.forward().cross(Vector3.UP)
	var goal := _heap.global_position
	for k in CLODS:
		var from: Vector3 = _act.hand(side < 0.0) + Vector3.UP * 0.05
		var to := goal + Vector3(randf_range(-0.28, 0.28), 0.05 + 0.03 * i, randf_range(-0.28, 0.28))
		Dirt.fling(self, from, to, THROW_SECONDS + randf_range(-0.06, 0.12), randf_range(0.7, 1.5), right * side * randf_range(0.15, 0.4))
	var grown := (i + 1.0) / SCOOPS
	var tween := create_tween()
	tween.tween_interval(THROW_SECONDS * 0.9)
	tween.tween_callback(_heap.show)
	tween.tween_property(_heap, ^"scale", Vector3(0.45 + 0.55 * grown, 0.25 + 0.75 * grown, 0.45 + 0.55 * grown), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hit_wood() -> void:
	Act.sound(self, wood_sound, global_position)
	Dirt.puff(self, global_position + Vector3.DOWN * 0.1, 0.15, 0.5, Dirt.WOOD, 0.2)
	_act.kick(0.5)
	var tween := create_tween()
	tween.tween_property(chest, ^"position:y", _up.y - WAITING - 0.03, 0.04)
	tween.tween_property(chest, ^"position:y", _up.y - WAITING, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _heave() -> void:
	Act.sound(self, heave_sound, global_position)
	_tween = create_tween()
	_tween.tween_method(_strain, 0.0, 1.0, 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _strain(amount: float) -> void:
	_look.set_shader_parameter(&"bulge", amount)
	_look.set_shader_parameter(&"crack", amount)
	_light.light_energy = GOLD_LIGHT * 0.5 * amount
	chest.position = _up + Vector3(randf_range(-1.0, 1.0) * 0.012 * amount, -WAITING + 0.12 * amount, 0.0)
	if _act != null:
		_act.kick(0.35 * amount)


func _burst() -> void:
	_dug = true
	Inventory.remove(painting, 1)
	var player := _act.player
	Act.sound(self, burst_sound, global_position)
	_act.kick(1.0)
	_act.step_back(BACK_AWAY, 0.32)
	_look.set_shader_parameter(&"crack", 0.0)
	_shape(&"bulge", 0.0, 0.12)
	_shape(&"fill", 1.0, 0.16)
	_shape(&"flat_out", 1.0, 0.3)
	Dirt.puff(self, global_position + Vector3.UP * 0.1, 0.4, 1.5, Dirt.EARTH, 0.34)
	for k in 18:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (k + randf()) / 18.0)
		Dirt.fling(self, global_position + way * 0.2 + Vector3.UP * 0.2, global_position + way * randf_range(0.8, 1.7), randf_range(0.5, 0.8), randf_range(0.8, 1.9), Vector3.ZERO)
	_light.light_energy = GOLD_LIGHT * 2.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_leap, 0.0, 1.0, FLIGHT)
	_tween.tween_callback(_land)
	_tween.tween_method(_hop, 0.0, 1.0, 0.17)
	_tween.parallel().tween_property(_light, ^"light_energy", 0.0, 0.5)
	_tween.tween_interval(maxf(LID_AFTER - FLIGHT - 0.17, 0.01))
	_tween.tween_callback(_open_chest.bind(player))


func _open_chest(player: Player) -> void:
	chest.burst(player)
	chest.collision_layer = _chest_layer


func _leap(part: float) -> void:
	var start := -WAITING + 0.12
	var height := lerpf(start, 0.0, part) + LEAP * 4.0 * part * (1.0 - part)
	chest.position = _up + Vector3.UP * height
	chest.rotation = Vector3(-0.35 * sin(part * PI), _local_yaw(), 0.16 * sin(part * TAU))


func _hop(part: float) -> void:
	chest.position = _up + Vector3.UP * BOUNCE * 4.0 * part * (1.0 - part)
	chest.rotation = Vector3(0.05 * sin(part * PI), _local_yaw(), 0.0)


func _land() -> void:
	Act.sound(self, land_sound, global_position)
	Dirt.puff(self, global_position + Vector3.UP * 0.03, 0.4, 0.8, Dirt.EARTH, 0.26)
	if _act != null:
		_act.kick(0.45)
	for k in 7:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (k + randf()) / 7.0)
		Dirt.fling(self, global_position + way * 0.18 + Vector3.UP * 0.5, global_position + way * randf_range(0.42, 0.6), randf_range(0.3, 0.55), randf_range(0.6, 1.1), Vector3.ZERO)


func _on_ended(_whole: bool) -> void:
	_act = null
	if _dug:
		_harden_heap()
	else:
		_close()


func _close() -> void:
	if _tween != null:
		_tween.kill()
	_look.set_shader_parameter(&"crack", 0.0)
	_light.light_energy = 0.0
	_shape(&"dig", 0.0, SHUT_SECONDS)
	_shape(&"bulge", 0.0, SHUT_SECONDS)
	_bury()
	var tween := create_tween()
	tween.tween_property(_heap, ^"scale", Vector3.ONE * 0.05, SHUT_SECONDS)
	tween.tween_callback(_heap.hide)


func _shape(part: StringName, goal: float, seconds: float) -> void:
	var now: Variant = _look.get_shader_parameter(part)
	create_tween().tween_method(func(value: float) -> void: _look.set_shader_parameter(part, value), 0.0 if now == null else float(now), goal, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _free_side(player: Player) -> float:
	var way := player.global_position - global_position
	var first := atan2(way.x, way.z) if Vector2(way.x, way.z).length() > 0.05 else global_rotation.y
	for i in 12:
		var yaw := first + deg_to_rad(30.0) * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0)
		var away := Vector3(sin(yaw), 0.0, cos(yaw))
		if _is_free(player, away * STAND_OFF) and _is_free(player, away * (STAND_OFF + BACK_AWAY)):
			return yaw
	return first


func _is_free(player: Player, away: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = BODY
	body.height = 0.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = global_position + away + Vector3.UP * 0.65
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _face(yaw: float) -> void:
	_yaw = wrapf(yaw, -PI, PI)
	var away := Vector3(sin(_yaw), 0.0, cos(_yaw))
	chest.rotation = Vector3(0.0, _local_yaw(), 0.0)
	var near := _earth.global_basis.inverse() * away
	_look.set_shader_parameter(&"front", Vector2(near.x, near.z).normalized())
	_heap.global_rotation = Vector3(0.0, _yaw * 3.0, 0.0)


func _local_yaw() -> float:
	return _yaw - (chest.get_parent() as Node3D).global_rotation.y


func _on_ground(spot: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN * 2.0, 1))
	return hit.position if not hit.is_empty() else spot


func _bury() -> void:
	chest.hide()
	chest.collision_layer = 0
	chest.position = _up + Vector3.DOWN * (WAITING + 0.3)


func _show_dug() -> void:
	chest.show()
	chest.position = _up
	chest.collision_layer = _chest_layer
	for part: StringName in [&"dig", &"fill", &"flat_out"]:
		_look.set_shader_parameter(part, 1.0)
	_heap.scale = Vector3.ONE
	_heap.show()
	_harden_heap()


func _harden_heap() -> void:
	_heap_body.position = _heap_spot
	($HeapBody/Dome as CollisionShape3D).set_deferred(&"disabled", false)


func _fit_ground() -> void:
	if Inventory.has(painting):
		_appear()
	if terrain == null:
		return
	var data: Object = terrain.get(&"data")
	var land := PackedFloat32Array()
	for z in range(-2, 3):
		for x in range(-2, 3):
			land.append(data.get_height(global_position + Vector3(x, 0.0, z)) - global_position.y)
	_look.set_shader_parameter(&"land", land)
	_look.set_shader_parameter(&"dent", DENT)
	var up := Vector3(land[11] - land[13], 2.0, land[7] - land[17]).normalized()
	_mound.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), Vector3.UP * land[12])
	await get_tree().process_frame
	await get_tree().process_frame
	_ground_ready = true
	if _shown:
		_lower_ground()


func _lower_ground() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var data: Object = terrain.get(&"data")
	var region: Vector2i = data.get_region_location(global_position)
	var layer: int = data.get_region_id(region)
	var size: int = terrain.get(&"region_size")
	var spacing: float = terrain.get(&"vertex_spacing")
	var heights: Image = data.get_height_maps()[layer].duplicate()
	for other: Node3D in get_tree().get_nodes_in_group(GROUP):
		var spot := Vector2i((Vector2(other.global_position.x, other.global_position.z) / spacing).round()) - region * size
		if Rect2i(0, 0, size, size).has_point(spot):
			heights.set_pixelv(spot, Color(heights.get_pixelv(spot).r - DENT, 0.0, 0.0))
	RenderingServer.texture_2d_update(data.get_height_maps_rid(), heights, layer)


func save_state() -> Dictionary:
	return {"dug": _dug, "turn": _yaw, "heap": [_heap_spot.x, _heap_spot.y, _heap_spot.z]}


func load_state(data: Dictionary) -> void:
	_dug = data.get("dug", false) == true
	if _dug or Inventory.has(painting):
		_appear()
	if _dug:
		_face(float(data.get("turn", _yaw)))
		var heap: Variant = data.get("heap")
		if heap is Array and heap.size() == 3:
			_heap_spot = Vector3(heap[0], heap[1], heap[2])
			_heap.position = _heap_spot
		_show_dug()
