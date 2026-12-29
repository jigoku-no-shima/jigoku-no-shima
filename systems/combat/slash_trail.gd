class_name SlashTrail
extends MeshInstance3D

const SUBSTEPS := 8

@export var bones: Skeleton3D

var _style: SlashStyle
var _base: Node3D
var _tip: Node3D
var _thrust: bool = false
var _lean: float = 0.0
var _recording: bool = false
var _clock: float = 0.0
var _times: PackedFloat64Array = []
var _bases: PackedVector3Array = []
var _tips: PackedVector3Array = []
var _paint: ShaderMaterial

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = ImmediateMesh.new()
	_paint = material_override as ShaderMaterial
	visible = false
	bones.skeleton_updated.connect(_sample)

func begin(style: SlashStyle, base: Node3D, tip: Node3D, thrust: bool) -> void:
	_style = style
	_base = base
	_tip = tip
	_thrust = thrust
	_lean = 0.0
	_times.clear()
	_bases.clear()
	_tips.clear()
	_paint.set_shader_parameter(&"core", style.core_color)
	_paint.set_shader_parameter(&"body", style.body_color)
	_paint.set_shader_parameter(&"fill", style.fill)
	_paint.set_shader_parameter(&"torn", style.torn)
	_paint.set_shader_parameter(&"glow", style.glow)
	_paint.set_shader_parameter(&"thrust", thrust)
	_paint.set_shader_parameter(&"seed", randi() % 1000)
	_recording = true
	visible = true

func end() -> void:
	_recording = false

func direction() -> Vector3:
	var last := _tips.size() - 1
	return (_tips[last] - _tips[maxi(last - 2, 0)]).normalized() if last > 0 else Vector3.ZERO

func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if not _recording:
		_draw_trail()

func _sample() -> void:
	if not _recording:
		return
	if not is_instance_valid(_base) or not is_instance_valid(_tip):
		_recording = false
		return
	if not _times.is_empty() and _clock <= _times[-1]:
		return
	_times.append(_clock)
	_bases.append(_base.global_position)
	_tips.append(_base.global_position.lerp(_tip.global_position, _style.reach))
	_draw_trail()

func _draw_trail() -> void:
	var strip := mesh as ImmediateMesh
	strip.clear_surfaces()
	var count := _times.size()
	var tail := _clock - _style.linger
	if count < 2 or tail >= _times[-1]:
		visible = _recording
		return
	var spine: PackedVector3Array = []
	var edge: PackedVector3Array = []
	var ages: PackedFloat32Array = []
	for i in count - 1:
		var before := maxi(i - 1, 0)
		var after := mini(i + 2, count - 1)
		var span := _times[i + 1] - _times[i]
		for s in SUBSTEPS + (1 if i == count - 2 else 0):
			var t := float(s) / SUBSTEPS
			var time := _times[i] + span * t
			if time < tail:
				continue
			ages.append(time)
			spine.append(_curve(_bases, before, i, after, t))
			edge.append(_curve(_tips, before, i, after, t))
	if ages.size() < 2:
		return
	_widen(spine, edge)
	var start := maxf(tail, _times[0])
	var length := maxf(_times[-1] - start, 0.001)
	var fade := 1.0 if _recording else clampf((_times[-1] - tail) / _style.linger, 0.0, 1.0)
	var travelled := 0.0
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in ages.size():
		if i > 0:
			travelled += edge[i].distance_to(edge[i - 1])
		var along := (ages[i] - start) / length
		strip.surface_set_color(Color(1.0, 1.0, 1.0, fade))
		strip.surface_set_uv(Vector2(along, 0.0))
		strip.surface_set_uv2(Vector2(travelled, 0.0))
		strip.surface_add_vertex(spine[i])
		strip.surface_set_uv(Vector2(along, 1.0))
		strip.surface_set_uv2(Vector2(travelled, 0.0))
		strip.surface_add_vertex(edge[i])
	strip.surface_end()

func _curve(points: PackedVector3Array, before: int, at: int, after: int, t: float) -> Vector3:
	return points[at].cubic_interpolate_in_time(points[at + 1], points[before], points[after], t,
			_times[at + 1] - _times[at], _times[before] - _times[at], _times[after] - _times[at])

func _widen(spine: PackedVector3Array, edge: PackedVector3Array) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	var sides: PackedVector3Array = []
	var side := Vector3.ZERO
	var seen := 0.0
	for i in edge.size():
		var along := edge[mini(i + 1, edge.size() - 1)] - edge[maxi(i - 1, 0)]
		var across := along.cross(eye - edge[i]).normalized()
		if across != Vector3.ZERO:
			side = across
		sides.append(side)
		seen += (edge[i] - spine[i]).dot(side)
	seen /= edge.size()
	if _lean == 0.0 or seen * _lean < -0.05:
		_lean = signf(seen) if seen != 0.0 else 1.0
	for i in edge.size():
		var missing := _style.width - (edge[i] - spine[i]).dot(sides[i]) * _lean
		if missing > 0.0:
			spine[i] -= sides[i] * _lean * missing
	if _thrust:
		var path := edge[-1] - edge[0]
		var out := eye - edge[-1]
		var half := sides[-1] * _lean * _style.width * 0.5 * smoothstep(0.1, 0.6, path.normalized().cross(out.normalized()).length())
		for i in edge.size():
			spine[i] = edge[i] - half
			edge[i] += half
