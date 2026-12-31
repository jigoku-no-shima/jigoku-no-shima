## Lighting and day/night cycle for the map.
## The sun, the moon and the stars follow one clock: the phase plus how far its timer has run.
extends Node3D

const DAY_PHASES := 4
const SUN_RISES := 605.0 / 720.0
const SUN_SETS := 295.0 / 720.0
const PATH_TILT := 78.0
const PATH_SOUTH := 34.0
const LOWEST_LIGHT := 0.14
const LAG_LEAST := deg_to_rad(0.35)
const LAG_MOST := deg_to_rad(6.0)
const LAG_JUMP := deg_to_rad(20.0)
const LAG_STEP := deg_to_rad(0.7)
const STEP_SECONDS := 0.15
const VIEW_MOVES := 0.25
const VIEW_TURNS := deg_to_rad(1.5)
const CLOUD_TURNS := 2.5
const FILL_GROUND := Color(0.2, 0.169, 0.133)
const PAINTS: Array[StringName] = [&"air_top", &"air_low", &"air_glow", &"air_across", &"sun_look", &"moon_look", &"cloud_lit", &"cloud_dark"]

@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var fireflies: GPUParticles3D = $SkyAnchor/Fireflies
@onready var timer: Timer = $DayNightTimer
@onready var sky_anchor: Node3D = $SkyAnchor
@onready var environment: Environment = $WorldEnvironment.environment

@export_group("Sky over the day")
@export var air_top: Gradient
@export var air_low: Gradient
@export var air_glow: Gradient
@export var air_across: Gradient
@export var sun_look: Gradient
@export var moon_look: Gradient
@export var cloud_lit: Gradient
@export var cloud_dark: Gradient
@export_group("Light over the day, alpha is the strength")
@export var light: Gradient
@export var fill_top: Gradient
@export var fill_low: Gradient

var phase := 0
var _days := 0
var _look: ShaderMaterial
var _light_way := Vector3.ZERO
var _view := Transform3D.IDENTITY
var _stepped := 0.0

func _ready() -> void:
	var sky := environment.sky.duplicate() as Sky
	_look = sky.sky_material.duplicate()
	sky.sky_material = _look
	environment = environment.duplicate()
	environment.sky = sky
	$WorldEnvironment.environment = environment
	timer.timeout.connect(_on_day_night_timer_timeout)
	set_day()

func _process(delta: float) -> void:
	_stepped += delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		sky_anchor.global_position = player.global_position
	refresh()

func _on_day_night_timer_timeout() -> void:
	_set_phase((phase + 1) % DAY_PHASES)

func set_day() -> void:
	_set_phase(0)

func set_sunset() -> void:
	_set_phase(1)

func set_night() -> void:
	_set_phase(2)

func set_sunrise() -> void:
	_set_phase(3)

func _set_phase(next: int) -> void:
	if next < phase:
		_days += 1
	phase = next
	fireflies.emitting = phase == 2
	refresh()

func clock() -> float:
	var part := 0.5 if timer.is_stopped() else clampf(1.0 - timer.time_left / timer.wait_time, 0.0, 1.0)
	return (phase + part) / DAY_PHASES

## Days since the game was opened, with the part of today that is over
func age() -> float:
	return _days + clock()

func refresh() -> void:
	var now := clock()
	var shine := light.sample(now)
	var energy := fill_top.sample(now).a
	environment.background_energy_multiplier = energy
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = energy
	sun_light.light_color = Color(shine, 1.0)
	sun_light.light_energy = shine.a
	paint(_look, now, energy)
	var from: Vector3 = _look.get_shader_parameter(&"sun_way")
	if from.y < 0.0:
		from = _look.get_shader_parameter(&"moon_way")
	from.y = maxf(from.y, LOWEST_LIGHT)
	_turn_light(from.normalized())
	_look.set_shader_parameter(&"cloud_drift", (_days + now) * CLOUD_TURNS)

func snap_light() -> void:
	_light_way = Vector3.ZERO
	refresh()

func _turn_light(way: Vector3) -> void:
	var lag := _light_way.angle_to(way) if _light_way != Vector3.ZERO else INF
	if lag > LAG_JUMP:
		_light_way = way
	elif lag > LAG_MOST or (lag > LAG_LEAST and _stepped >= STEP_SECONDS and _view_moved()):
		_light_way = _light_way.slerp(way, minf(LAG_STEP / lag, 1.0)).normalized()
	else:
		return
	_stepped = 0.0
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_view = camera.global_transform
	sun_light.global_basis = Basis.looking_at(-_light_way)

func _view_moved() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var now := camera.global_transform
	return now.origin.distance_to(_view.origin) > VIEW_MOVES or now.basis.z.angle_to(_view.basis.z) > VIEW_TURNS

func paint(look: ShaderMaterial, now: float, energy: float) -> void:
	now = fposmod(now, 1.0)
	var turn := _sun_turn(now)
	var sun := way_at(turn)
	look.set_shader_parameter(&"sun_way", sun)
	look.set_shader_parameter(&"moon_way", way_at(turn + PI))
	look.set_shader_parameter(&"star_axis", _axis())
	look.set_shader_parameter(&"star_turn", turn)
	look.set_shader_parameter(&"stars", smoothstep(-0.12, -0.42, sun.y) / energy)
	for part: StringName in PAINTS:
		look.set_shader_parameter(part, linear(get(part).sample(now)) / energy)
	look.set_shader_parameter(&"fill_top", linear(fill_top.sample(now)))
	look.set_shader_parameter(&"fill_low", linear(fill_low.sample(now)))
	look.set_shader_parameter(&"fill_ground", linear(FILL_GROUND))

func linear(color: Color) -> Vector3:
	var plain := color.srgb_to_linear()
	return Vector3(plain.r, plain.g, plain.b)

func _axis() -> Vector3:
	return Vector3(0.0, -cos(deg_to_rad(PATH_TILT)), sin(deg_to_rad(PATH_TILT)))

func way_at(turn: float) -> Vector3:
	var south := deg_to_rad(PATH_SOUTH)
	var top := Vector3(0.0, sin(deg_to_rad(PATH_TILT)), cos(deg_to_rad(PATH_TILT)))
	return (Vector3.RIGHT * cos(turn) + top * sin(turn)) * cos(south) + _axis() * sin(south)

func _sun_turn(now: float) -> float:
	var rise := asin(tan(deg_to_rad(PATH_SOUTH)) / tan(deg_to_rad(PATH_TILT)))
	var day := fposmod(SUN_SETS - SUN_RISES, 1.0)
	var since := fposmod(now - SUN_RISES, 1.0)
	if since < day:
		return lerpf(rise, PI - rise, since / day)
	return lerpf(PI - rise, TAU + rise, (since - day) / (1.0 - day))
