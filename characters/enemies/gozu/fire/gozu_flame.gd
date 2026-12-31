extends Node3D

const FIRE := preload("res://assets/cave/torch_live_fire.tscn")
const LOOK := preload("res://characters/enemies/gozu/fire/gozu_flame.gdshader")
const GLOW := Color(1.0, 0.5, 0.18)
const PIECES := 20
const TRAIL := 0.3
const STANDS := 1.3
const WIDE := 0.4
const EDGE := 2.4
const SWELL := 0.4
const CATCHES := 0.7
const SETTLES := 0.6
const RING := 0.95
const AHEAD := 0.35
const LOW := 2.6
const HIGH := 3.3
const LOOSE_BY := 0.55
const PICKS_UP := 1.5
const LONGEST_PULL := 4.0
const BEFORE := 2.4
const BENDS: Array[float] = [0.0, 2.0, -2.0, 4.0, -4.0]
const STEPS := 40
const BALL := 0.3
const EMBERS := 90
const BURST := 70
const BURST_TIME := 1.1
const LIGHT := 7.0
const REACH := 14.0

var torch: Node3D

var _horn: Node3D
var _circles := 1.0
var _flight := 1.0
var _seconds := 2.0
var _middle := Vector3.ZERO
var _from := Vector3.ZERO
var _first_angle := 0.0
var _turn := 0.0
var _bend := Vector3.ZERO
var _ribbon := ImmediateMesh.new()
var _look := ShaderMaterial.new()
var _shape := MeshInstance3D.new()
var _embers: GPUParticles3D
var _burst: GPUParticles3D
var _caught := false
var _light := OmniLight3D.new()

static func on(ending: BossEnding, horn: Node3D, side: Vector3, to: Node3D, circles: float, flight: float, least: float, skip: Array[RID]) -> Node3D:
	var flame: Node3D = new()
	flame.torch = to
	flame._horn = horn
	flame._circles = circles
	flame._flight = flight
	flame._seconds = circles + flight
	flame._middle = ending.boss.global_position + ending.way * AHEAD
	flame._from = flame._middle + side * 0.2 + Vector3.UP * LOW
	flame._first_angle = atan2(side.z, side.x)
	ending.add_child(flame)
	var out: Vector3 = to.global_position - flame._middle
	flame._turn = fposmod(atan2(-out.x, out.z) - flame._first_angle - least * TAU, TAU) + least * TAU
	flame._find_way(skip)
	return flame

func _ready() -> void:
	_look.shader = LOOK
	_look.set_shader_parameter(&"seed", randf() * 40.0)
	_shape.mesh = _ribbon
	_shape.material_override = _look
	_shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shape.top_level = true
	add_child(_shape)
	var fire := FIRE.instantiate()
	_embers = fire.get_node(^"Embers")
	fire.remove_child(_embers)
	fire.free()
	_embers.amount = EMBERS
	_embers.visibility_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)
	_embers.visibility_range_end = 0.0
	_embers.emitting = false
	add_child(_embers)
	_burst = _embers.duplicate()
	_burst.amount = BURST
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.lifetime = BURST_TIME
	var scatter: ParticleProcessMaterial = _burst.process_material.duplicate()
	scatter.spread = 75.0
	scatter.initial_velocity_min = 1.0
	scatter.initial_velocity_max = 3.6
	scatter.gravity = Vector3.DOWN * 3.0
	_burst.process_material = scatter
	add_child(_burst)
	_light.light_color = GLOW
	_light.omni_range = REACH
	_light.light_energy = 0.0
	add_child(_light)

func seconds() -> float:
	return _seconds

func arrived(moment: float) -> bool:
	return moment >= _seconds

func show_at(moment: float) -> void:
	if moment <= 0.0:
		_from = _horn.global_position
	var since := moment - _seconds
	var left := smoothstep(0.0, SWELL, moment) * (1.0 - smoothstep(0.0, SETTLES, since)) * (1.0 + CATCHES * smoothstep(-0.05, 0.12, since))
	if since >= 0.0 and not _caught:
		_caught = true
		_burst.global_position = place(1.0)
		_burst.restart()
	_shape.visible = left > 0.0
	_embers.emitting = moment > 0.0 and moment < _seconds
	_embers.global_position = place(moment / _seconds)
	_light.global_position = _embers.global_position + Vector3.UP * 0.3
	_light.light_energy = LIGHT * left
	if _shape.visible:
		_draw(moment, left)

func _draw(moment: float, left: float) -> void:
	var points := PackedVector3Array()
	var long := 0.0
	for i in PIECES + 1:
		var old := float(i) / PIECES
		points.append(place((moment - old * TRAIL) / _seconds) + Vector3.UP * STANDS * old * left)
		if i > 0:
			long += points[i].distance_to(points[i - 1])
	var eye := get_viewport().get_camera_3d().global_position
	var wide := WIDE * left / long
	_look.set_shader_parameter(&"thick", wide)
	_look.set_shader_parameter(&"strength", left)
	_ribbon.clear_surfaces()
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along := 0.0
	for i in PIECES + 1:
		var way := points[mini(i + 1, PIECES)] - points[maxi(i - 1, 0)]
		var side := way.cross(eye - points[i]).normalized()
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		for edge: float in [-EDGE, EDGE]:
			_ribbon.surface_set_uv(Vector2(edge * wide, along / long))
			_ribbon.surface_add_vertex(points[i] + side * edge * wide * long)
	_ribbon.surface_end()

func place(share: float) -> Vector3:
	var moment := clampf(share, 0.0, 1.0) * _seconds
	if moment < _circles:
		var part := moment / _circles
		return _from.lerp(_on_ring(part), smoothstep(0.0, LOOSE_BY, part))
	var from := _on_ring(1.0)
	var to := (torch.get_node(^"Fire") as Node3D).global_position
	var before := to + torch.global_basis.z.normalized() * BEFORE + Vector3.UP * 0.5 + _bend
	var angle := _first_angle + _turn
	var pull := minf(PICKS_UP * _turn / _circles * RING * _flight / 3.0, LONGEST_PULL)
	return from.bezier_interpolate(from + Vector3(-sin(angle), 0.0, cos(angle)) * pull + _bend * 0.5, before, to, (moment - _circles) / _flight)

func _on_ring(part: float) -> Vector3:
	var angle := _first_angle + _turn * pow(part, PICKS_UP)
	return _middle + Vector3(cos(angle), 0.0, sin(angle)) * RING + Vector3.UP * lerpf(LOW, HIGH, smoothstep(0.0, 1.0, part))

func _find_way(skip: Array[RID]) -> void:
	var across := (torch.global_position - _horn.global_position).cross(Vector3.UP).normalized()
	for bend in BENDS:
		_bend = across * bend
		if _is_free(skip):
			return
	_bend = Vector3.ZERO

func _is_free(skip: Array[RID]) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	(query.shape as SphereShape3D).radius = BALL
	query.collision_mask = 1
	query.exclude = skip
	var space := get_world_3d().direct_space_state
	for i in STEPS:
		query.transform.origin = place(float(i) / STEPS)
		query.motion = place(float(i + 1) / STEPS) - query.transform.origin if i < STEPS - 1 else Vector3.ZERO
		if space.cast_motion(query)[0] < 1.0:
			return false
	return true
