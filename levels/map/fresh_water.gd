extends Node3D

const GROUP := &"fresh_water"
const FOUL := &"foul_water"
const FILM := 0.07
const RIPPLES := 12
## The player's share, villagers use the rest
const OWN_RIPPLES := 8
const RIPPLE_SECONDS := 1.6
const RIPPLE_SPEED := 0.85
const STEP := 0.6
const REST_SECONDS := 1.5
const STEP_DROPS := 9
const FINE_DROPS := 12
const PLUNGE_SPEED := 2.0
const LEAP_SPEED := 1.5
const LEAP_POWER := 0.5
const PLUNGE_FULL := 4.6
const PLUNGE_DROPS := 40
const LEAP_DROPS := 18
const FULL_DEPTH := 0.5
const PUDDLE_LIFT := 0.07
const CROWN_SECONDS := 0.75
const RING_SECONDS := 1.5
const CLEAN_DROPS := Color(0.6, 0.72, 0.72)
const FOUL_DROPS := Color(0.47, 0.48, 0.17)
## Alpha is how solid a drop looks
const CLEAN_WATER := Color(0.66, 0.8, 0.84, 0.5)
const FOUL_WATER := Color(0.5, 0.51, 0.34, 0.5)
const BURST_SOLID := 0.8
const FOUL_PITCH := 0.72

@export var pools: Array[CSGPolygon3D] = []
@export var discs: Array[MeshInstance3D] = []
@export var puddles: Array[Node3D] = []
@export var streams: Array[Path3D] = []
@export var fields: Node3D
@export var looks: Array[ShaderMaterial] = []
@export var drops: GPUParticles3D
@export var crown: MeshInstance3D
@export var plunge_sound: AudioStream

var _areas: Array[Dictionary] = []
var _ripples := PackedVector4Array()
var _next := 0
var _next_other := 0
var _player: Player
var _last := Vector3.ZERO
var _still := 0.0
var _dry := false
var _foul := false
var _fall := 0.0
var _ring := Vector4.ZERO
var _burst := 1.0
var _since := CROWN_SECONDS
var _voice: AudioStreamPlayer


func _ready() -> void:
	add_to_group(GROUP)
	_ripples.resize(RIPPLES)
	for pool in pools:
		_add_pool(pool)
	if fields != null:
		for pool: CSGPolygon3D in fields.find_children("Water", "CSGPolygon3D", true, false):
			if pool.mode == CSGPolygon3D.MODE_DEPTH:
				_add_pool(pool)
	for disc in discs:
		_add_disc(disc, 0.0, true)
	for puddle in puddles:
		_add_disc(puddle.find_children("*_water", "MeshInstance3D", true, false)[0] as MeshInstance3D, PUDDLE_LIFT, false)
	for stream in streams:
		var wide := 0.0
		for corner in (stream.get_node(^"Water") as CSGPolygon3D).polygon:
			wide = maxf(wide, corner.x)
		_areas.append({"node": stream, "foul": stream.is_in_group(FOUL), "wide": wide, "box": _box_of(stream, stream.curve.get_baked_points()).grow(wide)})


func _add_pool(pool: CSGPolygon3D) -> void:
	var points := PackedVector3Array()
	for corner in pool.polygon:
		points.append(Vector3(corner.x, corner.y, 0.0))
	_areas.append({"node": pool, "foul": pool.is_in_group(FOUL), "shape": pool.polygon, "box": _box_of(pool, points)})


func _add_disc(disc: MeshInstance3D, lift: float, foul: bool) -> void:
	var size := disc.mesh.get_aabb()
	var middle := disc.to_global(size.get_center())
	var reach := maxf(size.size.x, size.size.z) * 0.5
	_areas.append({"node": disc, "foul": foul, "middle": size.get_center(), "half": size.size * 0.5, "lift": lift, "box": Rect2(middle.x - reach, middle.z - reach, reach * 2.0, reach * 2.0)})


func _box_of(node: Node3D, points: PackedVector3Array) -> Rect2:
	var first := node.to_global(points[0])
	var box := Rect2(first.x, first.z, 0.0, 0.0)
	for point in points:
		var at := node.to_global(point)
		box = box.expand(Vector2(at.x, at.z))
	return box


func level_at(at: Vector3) -> float:
	return _surface_at(at).x


func is_foul(at: Vector3) -> bool:
	return _surface_at(at).y > 0.0


func _surface_at(at: Vector3) -> Vector2:
	var surface := Vector2(-INF, 0.0)
	for area in _areas:
		var node: Node3D = area["node"]
		if (area["box"] as Rect2).has_point(Vector2(at.x, at.z)) and node.is_visible_in_tree():
			var level := _level_of(area, node, at)
			if level > surface.x:
				surface = Vector2(level, float(area["foul"]))
	return surface


func is_wet(at: Vector3) -> bool:
	return level_at(at) - FILM > at.y


func _level_of(area: Dictionary, node: Node3D, at: Vector3) -> float:
	var local := node.to_local(at)
	if area.has("shape"):
		return node.global_position.y + (node as CSGPolygon3D).depth if Geometry2D.is_point_in_polygon(Vector2(local.x, local.y), area["shape"]) else -INF
	if node is Path3D:
		var curve := (node as Path3D).curve
		var along := curve.get_closest_offset(local)
		var middle := curve.sample_baked(along)
		var front: Variant = (node.get_node(^"Water") as GeometryInstance3D).get_instance_shader_parameter(&"front")
		if front != null and along > float(front):
			return -INF
		return node.to_global(middle).y if Vector2(local.x - middle.x, local.z - middle.z).length() < area["wide"] else -INF
	var off: Vector3 = local - area["middle"]
	var half: Vector3 = area["half"]
	return node.to_global(area["middle"]).y + float(area["lift"]) if Vector2(off.x / half.x, off.z / half.z).length() < 1.0 else -INF


func _physics_process(delta: float) -> void:
	_spread(delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	var at := _player.global_position
	var surface := _surface_at(at)
	var level := surface.x
	if level > -INF:
		_foul = surface.y > 0.0
	var deep := level - FILM * 0.5 - at.y
	_still += delta
	if _dry and deep > 0.0 and deep < 1.5 and _fall > PLUNGE_SPEED:
		_plunge(Vector3(at.x, level, at.z), clampf(_fall / PLUNGE_FULL, 0.55, 1.4) * lerpf(0.6, 1.0, clampf(_depth(at, level) / FULL_DEPTH, 0.0, 1.0)))
	if not _dry and deep <= 0.0 and _player.velocity.y > LEAP_SPEED:
		_leap(Vector3(at.x, level if level > -INF else at.y, at.z))
	_dry = deep <= 0.0
	_fall = -_player.velocity.y
	if deep <= 0.0 or deep > 1.5:
		return
	var moved := Vector2(at.x - _last.x, at.z - _last.z).length() > STEP
	if moved or _still > REST_SECONDS:
		_ripples[_next] = Vector4(at.x, at.z, 0.18, 1.0 if moved else 0.45)
		_next = (_next + 1) % OWN_RIPPLES
		_still = 0.0
		_last = at
		if moved:
			_splash(Vector3(at.x, level, at.z))


## A villager's foot. False if it stays dry
func step_in(at: Vector3, size: float) -> bool:
	var surface := _surface_at(at)
	var deep := surface.x - FILM * 0.5 - at.y
	if deep <= 0.0 or deep > 1.5:
		return false
	_ripples[OWN_RIPPLES + _next_other] = Vector4(at.x, at.z, 0.12, 0.7 * size)
	_next_other = (_next_other + 1) % (RIPPLES - OWN_RIPPLES)
	var was := _foul
	_foul = surface.y > 0.0
	_splash(Vector3(at.x, surface.x, at.z), size)
	_foul = was
	return true


func _depth(at: Vector3, level: float) -> float:
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, level + 0.1, at.z), Vector3(at.x, level - 1.0, at.z), 1, [_player.get_rid()]))
	return level - (floor_hit["position"] as Vector3).y if not floor_hit.is_empty() else FULL_DEPTH


func _spread(delta: float) -> void:
	var alive := false
	for index in RIPPLES:
		var ripple := _ripples[index]
		if ripple.w > 0.0:
			ripple.z += RIPPLE_SPEED * delta
			ripple.w = maxf(ripple.w - delta / RIPPLE_SECONDS, 0.0)
			_ripples[index] = ripple
			alive = true
	if alive:
		_tell(&"ripples", _ripples)
	if _ring.w > 0.0:
		_ring.z += _burst * 1.5 * _ring.w * delta
		_ring.w = maxf(_ring.w - delta / RING_SECONDS, 0.0)
		_tell(&"splash", _ring)
	if crown.visible:
		_since += delta
		crown.set_instance_shader_parameter(&"age", minf(_since / CROWN_SECONDS, 1.0))
		crown.visible = _since < CROWN_SECONDS


func _tell(part: StringName, value: Variant) -> void:
	for look in looks:
		look.set_shader_parameter(part, value)


func _exit_tree() -> void:
	_ripples.fill(Vector4.ZERO)
	_tell(&"ripples", _ripples)
	_tell(&"splash", Vector4.ZERO)


func _leap(at: Vector3) -> void:
	_ring = Vector4(at.x, at.z, 0.2, 0.8)
	_burst = LEAP_POWER
	_place_drops(at)
	for index in LEAP_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_drop(way * randf_range(0.05, 0.25), way * randf_range(0.3, 1.0) + Vector3.UP * randf_range(1.6, 3.4), randf_range(0.8, 1.8), BURST_SOLID)
	_sound(LEAP_POWER)


func _plunge(at: Vector3, power: float) -> void:
	_burst = power
	_since = 0.0
	_ring = Vector4(at.x, at.z, 0.35 * power, 1.0)
	crown.global_position = at
	crown.set_instance_shader_parameter(&"turn", randf() * TAU)
	crown.set_instance_shader_parameter(&"power", power)
	(crown.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"foam_color", _drop_color())
	crown.show()
	_place_drops(at)
	for index in PLUNGE_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var tall := index % 4 == 0
		var out := way * (randf_range(0.2, 0.7) if tall else randf_range(1.0, 2.3))
		var lift := randf_range(3.4, 5.2) if tall else randf_range(1.8, 3.6)
		_drop(way * randf_range(0.05, 0.3) * power, (out + Vector3.UP * lift) * sqrt(power), randf_range(1.1, 2.9) * power, BURST_SOLID)
	_sound(power)


func _sound(power: float) -> void:
	if plunge_sound == null:
		return
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.bus = &"SFX"
		add_child(_voice)
	_voice.stream = plunge_sound
	_voice.volume_linear = 0.35 + 0.65 * minf(power, 1.0)
	_voice.pitch_scale = FOUL_PITCH if _foul else 1.0
	_voice.play()


func _splash(at: Vector3, size := 1.0) -> void:
	_place_drops(at)
	for index in STEP_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_drop(way * randf_range(0.1, 0.3) * size, (way * randf_range(0.4, 1.1) + Vector3.UP * randf_range(1.2, 2.4)) * sqrt(size), randf_range(0.5, 1.2) * size)
	for index in FINE_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_drop(way * randf_range(0.05, 0.25) * size, (way * randf_range(0.5, 1.5) + Vector3.UP * randf_range(1.4, 2.9)) * sqrt(size), randf_range(0.25, 0.5))


func _place_drops(at: Vector3) -> void:
	drops.global_position = at


func _drop(from: Vector3, speed: Vector3, size: float, solid := CLEAN_WATER.a) -> void:
	var spot := Transform3D(Basis.from_scale(Vector3.ONE * size), drops.global_position + from)
	drops.emit_particle(spot, speed, Color(FOUL_WATER if _foul else CLEAN_WATER, solid), Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR)


func _drop_color() -> Color:
	return FOUL_DROPS if _foul else CLEAN_DROPS
