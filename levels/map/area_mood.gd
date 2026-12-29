extends Area3D

const WAYS := 16

@export var sky_top := Color(0.45, 0.07, 0.05)
@export var sky_horizon := Color(0.8, 0.28, 0.14)
@export var fog_color := Color(0.65, 0.18, 0.1)
@export var fog_density: float = 0.006
@export_range(0.0, 1.0) var fog_on_sky: float = 0.5
@export var ramp_from_edge: bool = false
@export var exit_point := Vector3(205, 59.2, 143.5)
@export var ramp_start: float = 8.0
@export var ramp_end: float = 45.0
@export var fade_speed: float = 0.35
@export var air: Array[GPUParticles3D] = []
@export var air_height: float = 3.0

var _inside := false
var _player: Node3D
var _world_environment: WorldEnvironment
var _original: Environment
var _copy: Environment
var _sky: ShaderMaterial
var _weight := 0.0
var _written := -1.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_set_air(0.0)


func _process(delta: float) -> void:
	var target := _target_weight()
	_weight = move_toward(_weight, target, fade_speed * delta)
	if _player != null and is_instance_valid(_player):
		for particles in air:
			particles.global_position = _player.global_position + Vector3.UP * air_height
	_set_air(_weight)
	if _weight <= 0.0:
		_swap_out()
		return
	if _copy == null and not _swap_in():
		return
	if _world_environment.environment != _copy:
		if _world_environment.environment != _original:
			_weight = 0.0
			return
		_world_environment.environment = _copy
	_copy.background_energy_multiplier = _original.background_energy_multiplier
	_copy.ambient_light_energy = _original.ambient_light_energy
	_copy.ambient_light_sky_contribution = _original.ambient_light_sky_contribution
	_copy.fog_light_energy = _original.background_energy_multiplier
	var eased := smoothstep(0.0, 1.0, _weight)
	if eased == _written:
		return
	_written = eased
	_tint_sky(eased)
	_copy.fog_density = fog_density * eased
	_copy.fog_sky_affect = fog_on_sky * eased


func is_inside() -> bool:
	return _inside


func _target_weight() -> float:
	if not _inside or _player == null or not is_instance_valid(_player):
		return 0.0
	var reach := _depth_inside() if ramp_from_edge else Vector2(_player.global_position.x - exit_point.x, _player.global_position.z - exit_point.z).length()
	return clampf(inverse_lerp(ramp_start, ramp_end, reach), 0.0, 1.0)


func _depth_inside() -> float:
	var boxes: Array[Rect2] = []
	for child in get_children():
		var shape := child as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var corner := shape.global_position - size / 2.0
		boxes.append(Rect2(corner.x, corner.z, size.x, size.z))
	var from := Vector2(_player.global_position.x, _player.global_position.z)
	var depth := INF
	for i in WAYS:
		depth = minf(depth, _way_out(boxes, from, Vector2.from_angle(TAU * i / WAYS)))
	return depth


func _way_out(boxes: Array[Rect2], from: Vector2, way: Vector2) -> float:
	var out := 0.0
	var more := true
	while more:
		more = false
		for box in boxes:
			var at := from + way * (out + 0.01)
			if not box.has_point(at):
				continue
			var across := ((box.end.x if way.x > 0.0 else box.position.x) - from.x) / way.x if absf(way.x) > 0.001 else INF
			var along := ((box.end.y if way.y > 0.0 else box.position.y) - from.y) / way.y if absf(way.y) > 0.001 else INF
			out = maxf(minf(across, along), out + 0.01)
			more = true
	return out


func _set_air(weight: float) -> void:
	for particles in air:
		particles.amount_ratio = weight
		particles.emitting = weight > 0.0


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_inside = true
		_player = body


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		_inside = false


func _tint_sky(amount: float) -> void:
	var top := sky_top.srgb_to_linear()
	var low := sky_horizon.srgb_to_linear()
	_sky.set_shader_parameter(&"mood_top", Vector4(top.r, top.g, top.b, amount))
	_sky.set_shader_parameter(&"mood_low", Vector4(low.r, low.g, low.b, amount))


func _swap_in() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var found := scene.find_children("*", "WorldEnvironment", true, false)
	if found.is_empty():
		return false
	_world_environment = found[0]
	var source = _world_environment.get_parent().get("environment")
	_original = source if source is Environment else _world_environment.environment
	if _original == null or _original.sky == null or not _original.sky.sky_material is ShaderMaterial:
		return false
	_copy = _original.duplicate()
	_sky = _original.sky.sky_material
	_copy.fog_enabled = true
	_copy.fog_light_color = fog_color
	_copy.fog_density = 0.0
	_copy.fog_sky_affect = 0.0
	_written = -1.0
	return true


func _swap_out() -> void:
	if _copy == null:
		return
	if _world_environment != null and _world_environment.environment == _copy:
		_world_environment.environment = _original
	_tint_sky(0.0)
	_copy = null
	_sky = null
