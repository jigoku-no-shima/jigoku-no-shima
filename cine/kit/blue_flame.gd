@tool
extends Node3D

const BODY := preload("res://cine/kit/blue_flame.gdshader")
const GLOW := preload("res://cine/kit/flame_glow.gdshader")
const SPARK := preload("res://cine/kit/flame_spark.gdshader")
const COMET := preload("res://cine/kit/blue_comet.gdshader")
const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const Sim := preload("res://assets/vfx/live_fire/live_sim.gd")
const SOURCE := "res://cine/kit/blue_comet.glsl"

const GROUP := &"cine_fire"

const BLUE := {
	&"core": Color(0.86, 1.0, 1.0),
	&"flame": Color(0.2, 0.68, 0.95),
	&"fringe": Color(0.06, 0.2, 0.75),
}
const TURNING := {
	&"turning_core": Color(0.96, 0.92, 1.0),
	&"turning_flame": Color(0.6, 0.3, 0.95),
	&"turning_fringe": Color(0.3, 0.07, 0.68),
}
const FIRE := {
	&"fringe": [Color(0.035, 0.15, 0.66), Color(0.2, 0.04, 0.5), Color(0.5, 0.055, 0.015)],
	&"flame": [Color(0.12, 0.52, 0.97), Color(0.48, 0.2, 0.9), Color(0.95, 0.3, 0.045)],
	&"core": [Color(0.6, 0.87, 1.0), Color(0.86, 0.75, 1.0), Color(1.0, 0.72, 0.3)],
}
const RED := {
	&"red_core": Color(1.0, 0.93, 0.7),
	&"red_flame": Color(1.0, 0.36, 0.1),
	&"red_fringe": Color(0.62, 0.06, 0.03),
}
const POINTS := 24
const SPARKS := 26
const SPARK_LIFE := 1.5
const ASKEW := Vector3(-0.4025, 0.6918, 0.5995)
const CORNERS := 8
const ROOM := 1.5
const GLANCES := 7
const GLANCE := 0.05
const WIDE := 1.35
const UNIT := 2.3
const START := 18.0
const COMET_POINTS := 26
const ROUNDED: Array[int] = [3, 3, 3, 2, 2, 1, 1]
const EVEN := 2.4
const STRETCH := 3.0
const JUMP := 0.25
const CATCH_UP := 50
const REST: Array[float] = [270.0, 0.62, 760.0, 0.7, 2.4, 20.0, 4.0, 12.0]
const FLYING: Array[float] = [270.0, 0.62, 1100.0, 2.5, 2.4, 22.0, 4.0, 14.0]

@export_range(0.0, 1.0) var strength := 1.0
@export_range(0.0, 1.0) var body := 1.0
@export var red_at := Vector2(INF, INF)
@export var trail_seconds := 1.4
@export var trail_from := -INF
@export var light_energy := 3.0
@export var light_range := 14.0
@export var grid := Vector3i(56, 160, 56)
@export_range(0.0, 1.0) var streaming := 1.0

var path: Callable

var _time := 0.0
var _body: MeshInstance3D
var _glow: MeshInstance3D
var _sparks: MultiMeshInstance3D
var _light: OmniLight3D
var _sim: Sim
var _burning := false
var _fast := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 3.0
	_glow = _add(MeshInstance3D.new(), GLOW)
	_glow.mesh = card
	_take_sim()
	_body = _add(MeshInstance3D.new(), BODY if _sim == null else COMET)
	_body.mesh = ImmediateMesh.new()
	_body.top_level = true
	_body.global_transform = Transform3D.IDENTITY
	_body.material_override.render_priority = 1
	if _sim != null:
		_body.material_override.set_shader_parameter(&"fire", _sim.fire)
		_body.material_override.set_shader_parameter(&"glow", _sim.glow)
		_body.material_override.set_shader_parameter(&"grid", Vector3(grid))
		_body.material_override.set_shader_parameter(&"finest", 1.1 * WIDE / UNIT / grid.x)
		_body.material_override.set_shader_parameter(&"first_y", START / grid.y)
		_body.material_override.set_shader_parameter(&"inner", 0.48)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = card.duplicate()
	many.mesh.size = Vector2.ONE * 2.0
	many.instance_count = SPARKS
	_sparks = _add(MultiMeshInstance3D.new(), SPARK)
	_sparks.multimesh = many
	_sparks.top_level = true
	_sparks.extra_cull_margin = 4.0
	_light = OmniLight3D.new()
	_light.omni_attenuation = 1.3
	add_child(_light)
	seek(_time)


func _exit_tree() -> void:
	if _sim == null:
		return
	_count(false)
	_body.material_override = null
	Sim.give(_sim)
	_sim = null
	Sim.drop_spare(SOURCE)
	LiveFire.let_go()


func _take_sim() -> void:
	if Engine.is_editor_hint() or not Sim.can_run():
		return
	LiveFire.hold()
	Sim.prepare(SOURCE)
	_sim = Sim.take(grid, SOURCE)
	_sim.start_cold()


func _count(burns: bool) -> void:
	if burns != _burning:
		_burning = burns
		LiveFire.others += 1 if burns else -1


func seek(t: float) -> void:
	var gone := t - _time
	_time = t
	if path.is_valid():
		global_position = _at(t)
	if _body == null:
		return
	var size := _size()
	var power := strength * body
	for part: GeometryInstance3D in [_body, _glow, _sparks]:
		var look := part.material_override as ShaderMaterial
		look.set_shader_parameter(&"clock", t)
		look.set_shader_parameter(&"strength", power)
		look.set_shader_parameter(&"heart", global_position)
		look.set_shader_parameter(&"red", _red(t))
		part.visible = (strength if part == _body else power) > 0.0
	_light.visible = power > 0.0
	_light.light_color = tone().lerp(Color.WHITE, 0.15)
	_light.light_energy = light_energy * power * (1.0 + 0.09 * sin(t * 11.0) + 0.07 * sin(t * 17.3 + 1.0))
	_light.omni_range = light_range
	_light.light_specular = 0.2
	_light.position = Vector3.UP * 0.25
	_draw_fire(t, size)
	_burn(gone)
	_place_sparks(t, size)


func tone() -> Color:
	var red := _red(_time)
	if red < 0.5:
		return BLUE[&"flame"].lerp(TURNING[&"turning_flame"], red * 2.0)
	return TURNING[&"turning_flame"].lerp(RED[&"red_flame"], red * 2.0 - 1.0)


func _red(t: float) -> float:
	return smoothstep(red_at.x, red_at.y, t) if is_finite(red_at.x) else 0.0


func _size() -> float:
	return maxf(global_basis.y.length(), 0.001)


func _add(part: GeometryInstance3D, shader: Shader) -> GeometryInstance3D:
	var look := ShaderMaterial.new()
	look.shader = shader
	for colors: Dictionary in [BLUE, TURNING, RED]:
		for key: StringName in colors:
			look.set_shader_parameter(key, colors[key])
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _at(t: float) -> Vector3:
	if path.is_valid():
		return path.call(t)
	return global_position


func _draw_fire(t: float, size: float) -> void:
	var room := _body.mesh as ImmediateMesh
	room.clear_surfaces()
	if not _body.visible:
		return
	var head := _at(t)
	var eye := get_viewport().get_camera_3d()
	var away := maxf(head.distance_to(eye.global_position), 0.001) if eye != null else 5.0
	var speed := _at(maxf(t - 0.05, trail_from) if t > trail_from else t).distance_to(head) / 0.05 / size
	var fast := smoothstep(0.5, 5.0, speed) * (smoothstep(trail_from, trail_from + 0.3, t) if is_finite(trail_from) else 1.0)
	var sight := (head - eye.global_position) / away if eye != null else Vector3.FORWARD
	if not sight.is_normalized():
		sight = Vector3.FORWARD
	var ahead := _heading(t)
	var right := sight.cross(Vector3.UP).normalized() if absf(sight.y) < 0.99 else Vector3.RIGHT
	var over := right.cross(sight)
	var hidden := 0.0
	var turn := 0.0
	var last := 0.0
	var glance := GLANCE if is_finite(trail_from) else GLANCE * 0.4
	var upward := 0.3 if is_finite(trail_from) else 0.9
	for index in range(-GLANCES, GLANCES + 1):
		var way := _heading(t + index * glance)
		var along := smoothstep(0.6, 0.95, absf(way.dot(sight)))
		var tail := Vector3.UP * upward * along - way
		var angle := atan2(tail.dot(over), tail.dot(right))
		last = angle if index == -GLANCES else last + angle_difference(last, angle)
		var share := (1.0 - absf(index) / 8.0) / 8.0
		hidden += along * share
		turn += last * share
	hidden *= fast
	var tall := 1.7 if is_finite(trail_from) else 0.8
	var back := right * cos(turn) + over * sin(turn)
	var gather := _gather(t)
	var grown := lerpf(0.3, 1.0, strength)
	var long := lerpf(1.3, 2.9, fast) * grown
	var lift := lerpf(1.35, 0.4, fast) * grown
	var line := PackedVector4Array()
	var state := PackedVector4Array()
	var side := PackedVector3Array()
	var places := PackedVector3Array()
	var run := 0.0
	var flown := 0.0
	var before := head
	for index in POINTS:
		var age := trail_seconds * (1.0 - 0.7 * gather) * pow(float(index) / (POINTS - 1), 1.8)
		var birth := maxf(t - age, trail_from) if t > trail_from else t
		var place := _at(birth)
		flown += place.distance_to(before)
		before = place
		place = (head + (back * ahead.slide(sight).length() - sight * ahead.dot(sight) * (1.0 - 0.6 * hidden)) * flown).lerp(place, smoothstep(0.8, 5.0, flown / size))
		var near := minf(place.distance_to(eye.global_position) / away, 1.0) if eye != null else 1.0
		var rise := lift * (1.0 - exp(-age * 2.4))
		var wave := Vector3(sin(t * 4.3 - age * 7.0), 0.0, cos(t * 3.7 - age * 6.0)) * 0.1 * rise
		place += (Vector3.UP * (rise - 0.3 * grown * (1.0 - fast)) + wave + back * hidden * tall * (1.0 - exp(-flown / size / 1.6))) * size * near
		if index > 0:
			run += place.distance_to(places[index - 1]) / (size * near)
		places.append(place)
		var part := run / long
		var old := pow(float(index) / (POINTS - 1), 1.8)
		var left := pow(1.0 - old, 1.2) * fast * float(birth > trail_from) * (1.0 - hidden * smoothstep(0.35 * gather, 0.3 + 0.45 * gather, 1.0 - near))
		var full := lerpf(0.46, 0.5, fast) * grown * lerpf(0.4, 1.0, smoothstep(0.0, 0.25, part)) * pow(maxf(1.0 - part, 0.0), lerpf(0.45, 0.9, hidden)) * (1.0 + 0.6 * gather) * body
		var girth := maxf(full, 0.52 * (1.0 + 0.6 * gather) * left * smoothstep(0.2, 0.8, part))
		var heat := maxf((1.0 - 0.45 * part) * body * float(part < 1.0), 0.85 * left * smoothstep(0.3, 1.0, part)) * strength
		line.append(Vector4(place.x, place.y, place.z, girth * size * near))
		state.append(Vector4(minf(run, long) + 0.5 * maxf(run - long, 0.0), heat, lerpf(_red(birth), _red(t), 0.75), 0.5 * pow(minf(part, 1.0), 1.5) + 0.45 * old))
	for index in POINTS:
		var way := places[mini(index + 1, POINTS - 1)] - places[maxi(index - 1, 0)]
		side.append(ASKEW.cross(way).normalized())
	_fast = fast * (1.0 - 0.6 * gather) * streaming
	var look := _body.material_override as ShaderMaterial
	if _sim != null:
		_lay(look, places, head, size, eye)
		return
	look.set_shader_parameter(&"line", line)
	look.set_shader_parameter(&"state", state)
	look.set_shader_parameter(&"side", side)
	if eye != null:
		_cover(room, eye.global_transform, line)


func _lay(look: ShaderMaterial, places: PackedVector3Array, head: Vector3, size: float, eye: Camera3D) -> void:
	var cell := WIDE / grid.x
	var spots := PackedVector3Array([places[0]])
	var wide := PackedFloat32Array([size])
	var rows := PackedFloat32Array([START])
	var run := 0.0
	for index in range(1, places.size()):
		var near := size * minf(places[index].distance_to(eye.global_position) / maxf(head.distance_to(eye.global_position), 0.001), 1.0) if eye != null else size
		run += places[index].distance_to(places[index - 1]) / near
		if run < 0.02:
			continue
		spots.append(places[index])
		wide.append(near)
		rows.append(START + (minf(run, EVEN) + maxf(run - EVEN, 0.0) / STRETCH) / cell)
		if rows[-1] > grid.y:
			break
	if rows[-1] < grid.y:
		spots.append(spots[-1] + Vector3.UP * (grid.y - rows[-1]) * cell * wide[-1])
		wide.append(wide[-1])
		rows.append(grid.y)
	var neck := 1
	while neck < rows.size() - 1 and rows[neck] < START * 2.0:
		neck += 1
	spots.insert(0, places[0] + (places[0] - spots[neck]).normalized() * START * cell * size)
	wide.insert(0, size)
	rows.insert(0, 0.0)
	var line := PackedVector4Array()
	var at := 0
	for index in COMET_POINTS:
		var row := grid.y * index / (COMET_POINTS - 1.0)
		while at < rows.size() - 2 and rows[at + 1] < row:
			at += 1
		var share := clampf((row - rows[at]) / maxf(rows[at + 1] - rows[at], 0.001), 0.0, 1.0)
		var spot := (spots[at].lerp(spots[at + 1], share) - global_position) / (UNIT * size)
		line.append(Vector4(spot.x, spot.y, spot.z, WIDE * 0.5 * lerpf(wide[at], wide[at + 1], share) / (UNIT * size)))
	var last := COMET_POINTS - 1
	for step in ROUNDED:
		var before := line.duplicate()
		for index in range(1, last):
			var a := before[index - step] if index >= step else before[0] * 2.0 - before[step - index]
			var b := before[index + step] if index + step <= last else before[last] * 2.0 - before[2 * last - index - step]
			line[index] = before[index] * 0.5 + (a + b) * 0.25
	var sides := PackedVector4Array()
	var ways := PackedVector3Array()
	var room := PackedVector4Array()
	for index in COMET_POINTS:
		var way := line[mini(index + 1, COMET_POINTS - 1)] - line[maxi(index - 1, 0)]
		ways.append(Vector3(way.x, way.y, way.z).normalized())
		var side := ASKEW.cross(ways[-1]).normalized()
		sides.append(Vector4(side.x, side.y, side.z, index / (COMET_POINTS - 1.0)))
		room.append(line[index] * UNIT * size + Vector4(global_position.x, global_position.y, global_position.z, 0.0))
	look.set_shader_parameter(&"heart_at", global_position)
	look.set_shader_parameter(&"unit", UNIT * size)
	look.set_shader_parameter(&"places", line)
	look.set_shader_parameter(&"sides", sides)
	look.set_shader_parameter(&"ways", ways)
	look.set_shader_parameter(&"smoulder", _colour(&"fringe"))
	look.set_shader_parameter(&"body", _colour(&"flame"))
	look.set_shader_parameter(&"heart", _colour(&"core"))
	if eye != null:
		_cover(_body.mesh, eye.global_transform, room)


func _colour(part: StringName) -> Color:
	var red := _red(_time)
	var colours: Array = FIRE[part]
	return colours[0].lerp(colours[1], red * 2.0) if red < 0.5 else colours[1].lerp(colours[2], red * 2.0 - 1.0)


func _burn(gone: float) -> void:
	if _sim == null:
		return
	var was := _burning
	_count(_body.is_visible_in_tree())
	if not _burning:
		return
	var steps := _sim.steps(maxf(gone, 0.0))
	if not was or gone < 0.0 or gone > JUMP:
		_sim.start_cold()
		steps = 1 if gone >= 0.0 and gone <= JUMP else CATCH_UP
	_sim.run_steps(steps, _now())


func _now() -> PackedFloat32Array:
	var share := grid.x / 56.0
	var data := PackedFloat32Array([grid.x, grid.y, grid.z, 0.0, 0.0, 0.0, 0.0, 0.0])
	data.append_array([lerpf(5.0, 10.5, strength) * lerpf(0.6, 1.0, body) * share, START, 6.0, minf(strength * 1.5, 1.0) * body])
	data.append_array([lerpf(0.0, 0.1, streaming), 0.0, lerpf(lerpf(2.1, 1.7, streaming), 0.7, _fast), 700.0 * _fast])
	for index in REST.size():
		data.append(lerpf(REST[index], FLYING[index], maxf(_fast, 1.0 - streaming) if index == 2 or index == 7 else _fast))
	data.resize(44)
	return data


func _heading(t: float) -> Vector3:
	if t < trail_from:
		t = trail_from + 0.01
	return (_at(t + 0.05) - _at(maxf(t - 0.2, trail_from))).normalized()


func _gather(t: float) -> float:
	if not is_finite(trail_from) or t <= trail_from:
		return 0.0
	var before := 0.0
	for index in 7:
		before += _at(maxf(t - 0.2 - index * 0.1, trail_from)).distance_to(_at(maxf(t - 0.3 - index * 0.1, trail_from))) / 0.7
	var now := _at(t + 0.06).distance_to(_at(t - 0.06)) / 0.12
	return smoothstep(0.05, 0.55, 1.0 - now / maxf(before, 1.0)) * smoothstep(trail_from + 0.6, trail_from + 1.2, t)


func _cover(room: ImmediateMesh, eye: Transform3D, line: PackedVector4Array) -> void:
	var spots := PackedVector2Array()
	var far := 0.5
	var back := eye.affine_inverse()
	for point in line:
		var place := back * Vector3(point.x, point.y, point.z)
		var wide := point.w * ROOM
		var deep := maxf(-place.z - wide, 0.1)
		far = maxf(far, wide - place.z)
		for corner in CORNERS:
			spots.append((Vector2(place.x, place.y) + Vector2.from_angle(corner * TAU / CORNERS) * wide * 1.09) / deep)
	var edge := Geometry2D.convex_hull(spots)
	room.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1, edge.size() - 2):
		for spot: Vector2 in [edge[0], edge[index], edge[index + 1]]:
			room.surface_add_vertex(eye * (Vector3(spot.x, spot.y, -1.0) * far))
	room.surface_end()


func _place_sparks(t: float, size: float) -> void:
	var many := _sparks.multimesh
	for index in SPARKS:
		var turn := t / SPARK_LIFE + float(index) / SPARKS
		var beat := floori(turn)
		var age := (turn - beat) * SPARK_LIFE
		var dice := RandomNumberGenerator.new()
		dice.seed = beat * 1009 + index * 31
		var off := Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-0.2, 1.0), dice.randf_range(-1.0, 1.0))
		var drift := off * 0.22 + off * age * 0.32 + Vector3.UP * age * 0.55
		drift += Vector3(sin(age * 5.0 + index), 0.0, cos(age * 4.0 + index)) * 0.08 * age
		var grain := dice.randf_range(0.025, 0.065) * smoothstep(0.0, 0.1, age) * (1.0 - age / SPARK_LIFE)
		many.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * maxf(grain * size, 0.0001)), _at(t - age) + drift * size))
