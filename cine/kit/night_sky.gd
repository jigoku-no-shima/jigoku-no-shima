@tool
extends Node3D

const LOOK := preload("res://cine/kit/night_sky.gdshader")
const BOLT := preload("res://cine/kit/lightning.gdshader")
const GROUP := &"cine_sky"

const NIGHT := {
	&"horizon_color": Color(0.17, 0.24, 0.35),
	&"top_color": Color(0.03, 0.045, 0.1),
	&"glow_color": Color(0.42, 0.56, 0.8),
	&"cloud_dark": Color(0.045, 0.06, 0.115),
	&"cloud_light": Color(0.28, 0.37, 0.51),
}
const DAWN := {
	&"horizon_color": Color(1.0, 0.72, 0.46),
	&"top_color": Color(0.15, 0.27, 0.56),
	&"glow_color": Color(1.0, 0.72, 0.4),
	&"cloud_dark": Color(0.55, 0.42, 0.52),
	&"cloud_light": Color(1.0, 0.78, 0.62),
}
const DAWN_HAZE := Vector2(620.0, 2700.0)
const NIGHT_AMBIENT := Color(0.3, 0.42, 0.66)
const DAWN_AMBIENT := Color(0.66, 0.68, 0.8)
const NIGHT_KEY := Color(0.55, 0.7, 1.0)
const DAWN_KEY := Color(1.0, 0.82, 0.58)
const FLASH := Color(0.6, 0.74, 1.0)

@export_range(0.0, 1.0) var dawn := 0.0
@export var haze_from := 60.0
@export var haze_to := 2100.0
@export var moon_way := Vector3(0.35, 0.34, -1.0)
@export var sun_way := Vector3(1.0, 0.16, -0.75)
@export var wind := Vector2(1.0, 0.35)
@export var own_world := true

var _time := 0.0
var _flash := 0.0
var _flash_way := Vector3(0.0, 0.2, -1.0)
var _look: ShaderMaterial
var _dome: MeshInstance3D
var _world: WorldEnvironment
var _key: DirectionalLight3D
var _strike: DirectionalLight3D
var _bolt: MeshInstance3D
var _halo: MeshInstance3D
var _drawn: Array = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 900
	add_to_group(GROUP)
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	_dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	_dome.mesh = ball
	_dome.material_override = _look
	_dome.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dome)
	if own_world:
		_make_world()
	_key = _make_light(true)
	_strike = _make_light(false)
	_strike.light_color = FLASH
	_bolt = _make_bolt(0.0)
	_halo = _make_bolt(1.0)
	_apply()


func _process(_delta: float) -> void:
	_apply()


func seek(t: float) -> void:
	_time = t
	_apply()


func flash(amount: float) -> void:
	_flash = amount


func bolt(from: Vector3, to: Vector3, seed_value: int, amount: float) -> void:
	_bolt.visible = amount > 0.0
	_halo.visible = amount > 0.0
	if amount <= 0.0:
		return
	if _drawn != [from, to, seed_value]:
		_drawn = [from, to, seed_value]
		var drawn := _draw_bolt(from, to, seed_value)
		_bolt.mesh = drawn
		_halo.mesh = drawn
	_bolt.material_override.set_shader_parameter(&"amount", amount)
	_halo.material_override.set_shader_parameter(&"amount", amount)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_flash_way = (from.lerp(to, 0.35) - camera.global_position).normalized()


func flicker(since: float) -> float:
	if since < 0.0 or since > 0.9:
		return 0.0
	return clampf(exp(-since * 16.0) + 0.75 * exp(-absf(since - 0.17) * 26.0) + 0.5 * exp(-absf(since - 0.3) * 14.0) * float(since > 0.2), 0.0, 1.0)


func air() -> Dictionary:
	var values := {
		&"glow_dir": _way(),
		&"glow_power": lerpf(0.55, 0.9, dawn),
		&"sky_curve": lerpf(4.0, 7.0, dawn),
		&"flash_dir": _flash_way,
		&"flash": _flash,
		&"haze_from": lerpf(haze_from, DAWN_HAZE.x, dawn),
		&"haze_to": lerpf(haze_to, DAWN_HAZE.y, dawn),
	}
	for key: StringName in [&"horizon_color", &"top_color", &"glow_color"]:
		values[key] = _blend(NIGHT[key], DAWN[key])
	return values


func _blend(night: Color, day: Color) -> Color:
	return night.lerp(day, dawn)


func _way() -> Vector3:
	return moon_way.normalized().slerp(sun_way.normalized(), smoothstep(0.1, 0.5, dawn))


func _exposure() -> float:
	var camera := get_viewport().get_camera_3d()
	var lens: CameraAttributes = camera.attributes if camera != null else null
	if lens == null and _world != null:
		lens = _world.camera_attributes
	return lens.exposure_multiplier if lens != null else 1.0


func _make_world() -> void:
	_world = WorldEnvironment.new()
	var air_look := Environment.new()
	air_look.background_mode = Environment.BG_COLOR
	air_look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air_look.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air_look.glow_enabled = true
	air_look.fog_enabled = true
	air_look.fog_mode = Environment.FOG_MODE_DEPTH
	air_look.fog_density = 1.0
	air_look.fog_depth_curve = 0.7
	air_look.fog_sky_affect = 0.0
	_world.environment = air_look
	add_child(_world)


func _make_light(shadow: bool) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.shadow_enabled = shadow
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 60.0
	light.shadow_opacity = 0.75
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	return light


func _make_bolt(halo: float) -> MeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = BOLT
	look.set_shader_parameter(&"halo", halo)
	var part := MeshInstance3D.new()
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.top_level = true
	part.extra_cull_margin = 200.0
	part.visible = false
	add_child(part)
	return part


func _apply() -> void:
	if _look == null:
		return
	var values := air()
	for key: StringName in values:
		_look.set_shader_parameter(key, values[key])
	_look.set_shader_parameter(&"clock", _time)
	_look.set_shader_parameter(&"cover", lerpf(1.0, 0.45, dawn))
	_look.set_shader_parameter(&"wind", wind)
	_look.set_shader_parameter(&"brightness", _exposure())
	_look.set_shader_parameter(&"sun", smoothstep(0.35, 0.8, dawn))
	_look.set_shader_parameter(&"cloud_dark", _blend(NIGHT[&"cloud_dark"], DAWN[&"cloud_dark"]))
	_look.set_shader_parameter(&"cloud_light", _blend(NIGHT[&"cloud_light"], DAWN[&"cloud_light"]))
	_key.light_color = _blend(NIGHT_KEY, DAWN_KEY)
	_key.light_energy = lerpf(0.8, 1.6, dawn)
	_key.light_specular = 0.05 * (1.0 - smoothstep(0.0, 0.2, dawn)) + 0.3 * smoothstep(0.75, 1.0, dawn)
	_key.global_basis = Basis.looking_at(-(_way().rotated(Vector3.UP, lerpf(1.1, 0.0, dawn)) + Vector3.UP * lerpf(0.9, 0.35, dawn)).normalized())
	_strike.visible = _flash > 0.0
	_strike.light_energy = _flash * 1.5
	_strike.light_specular = 0.15
	_strike.global_basis = Basis.looking_at(-(_flash_way + Vector3.UP * 0.55).normalized())
	if _world == null:
		return
	var env := _world.environment
	env.ambient_light_color = _blend(NIGHT_AMBIENT, DAWN_AMBIENT).lerp(FLASH, clampf(_flash, 0.0, 1.0) * 0.5)
	env.ambient_light_energy = lerpf(0.6, 0.85, dawn) + _flash * 0.45
	env.background_color = values[&"horizon_color"]
	env.fog_light_color = (values[&"horizon_color"] as Color).lerp(FLASH, clampf(_flash, 0.0, 1.0) * 0.45)
	env.fog_depth_begin = values[&"haze_from"]
	env.fog_depth_end = values[&"haze_to"]


func _draw_bolt(from: Vector3, to: Vector3, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := _jag(from, to, 5, 0.2, rng)
	_strip(tool, trunk, 1.0, 0.55, 1.0)
	for index in 7:
		var start := rng.randi_range(3, trunk.size() - 6)
		var rest := (to - trunk[start]) * rng.randf_range(0.35, 0.75)
		var out := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.15, 0.35), rng.randf_range(-1.0, 1.0)) * rest.length() * 0.75
		var limb := _jag(trunk[start], trunk[start] + rest + out, 4, 0.22, rng)
		_strip(tool, limb, 0.5, 0.0, 0.7)
		if index % 2 == 0:
			var twig := limb[rng.randi_range(4, 9)]
			_strip(tool, _jag(twig, twig + rest * 0.4 - out * 0.35, 3, 0.25, rng), 0.3, 0.0, 0.5)
	return tool.commit()


func _jag(from: Vector3, to: Vector3, rounds: int, rough: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var points := PackedVector3Array([from, to])
	for round_index in rounds:
		var finer := PackedVector3Array()
		for index in points.size() - 1:
			var part := points[index + 1] - points[index]
			var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5), rng.randf_range(-1.0, 1.0)) * part.length() * rough
			finer.append(points[index])
			finer.append(points[index].lerp(points[index + 1], rng.randf_range(0.35, 0.65)) + off)
		finer.append(to)
		points = finer
	return points


func _strip(tool: SurfaceTool, points: PackedVector3Array, thick: float, thin: float, power: float) -> void:
	var last := points.size() - 1
	for index in last:
		for corner: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1)]:
			var at := index + corner.x
			var along := (points[mini(at + 1, last)] - points[maxi(at - 1, 0)]).normalized()
			tool.set_color(Color(power, power, power))
			tool.set_normal(along)
			tool.set_uv(Vector2(corner.y, lerpf(thick, thin, float(at) / last)))
			tool.add_vertex(points[at])
