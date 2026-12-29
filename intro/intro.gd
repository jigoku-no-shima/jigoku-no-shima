extends Node3D

const MENU_SCENE := preload("res://menu/start_menu.tscn")
const LETTERS := Vector2(568.0, 63.0)
const MARGIN := 96.0
const WARM_FRAMES := 6
const FADE_OUT := 0.25
const FADE_IN := 0.5

static var _played_once := false

@export_group("Timing (seconds)")
@export var spark_at := 0.7
@export var fog_at := Vector2(2.5, 4.7)
@export var launch_at := 3.7
@export var lit_at: Array[float] = [5.75, 6.65, 7.45, 8.15, 8.8]
@export var lit_time := 1.0
@export var red_at := Vector2(9.35, 9.9)
@export var glow_at := 10.05
@export var write_at := Vector2(10.75, 12.0)
@export var burn_at := 11.75
@export var menu_at := 12.9
@export var end_at := 14.0

@export_group("Camera")
@export var from_place := Vector3(20.0, 2.9, 880.0)
@export var from_pull := Vector3(20.0, 2.0, 660.0)
@export var to_pull := Vector3(-60.0, 120.0, 620.0)
@export var to_place := Vector3(-55.0, 155.0, 455.0)
@export var from_look := Vector3(150.0, 14.0, 560.0)
@export var to_look := Vector3(272.0, 84.0, 170.0)
@export var from_fov := 54.0
@export var to_fov := 50.0
@export var swoop := Vector2(3.4, 10.3)
@export var drift := Vector3(16.0, 3.0, 0.0)
@export var drift_time := 70.0

@export_group("Look")
@export var fog_from := 330.0
@export var fog_to := 4500.0
@export var crater_light := 260.0
@export var first_bolt: Array[Vector3] = [Vector3(420.0, 430.0, -260.0), Vector3(322.0, 96.0, 40.0)]
@export var second_bolt: Array[Vector3] = [Vector3(700.0, 460.0, -420.0), Vector3(640.0, 0.0, -300.0)]
@export var title_place := Vector2(0.5, 0.27)
@export var title_size := 1.5

var _now := 0.0
var _times := PackedFloat32Array()
var _places := PackedVector3Array()
var _warm := 0
var _skipping := false
var _menu: Control
var _main: Control
var _menu_title: Label
var _menu_music: AudioStreamPlayer
var _blur: ShaderMaterial
var _blur_end: Dictionary[StringName, float] = {}

@onready var _camera: Camera3D = $Camera3D
@onready var _island: Node3D = $FarIsland
@onready var _summit: Node3D = $FarIsland/Summit
@onready var _sky: Node3D = $NightSky
@onready var _sea: Node3D = $StormSea
@onready var _fog: Node3D = $Fog
@onready var _fog_look: ShaderMaterial = $Fog/Bank1.mesh.material
@onready var _crater_light: OmniLight3D = $CraterLight
@onready var _flame: Node3D = $BlueFlame
@onready var _comet: MeshInstance3D = $Comet
@onready var _sea_glow: Node3D = $SeaGlow
@onready var _ui: CanvasLayer = $UI
@onready var _title: ColorRect = $UI/Title
@onready var _fade: ColorRect = $UI/Fade
@onready var _music: AudioStreamPlayer = $Music


func _ready() -> void:
	_plan_flame()
	_flame.path = _flame_at
	_flame.remove_from_group(&"cine_fire")
	_comet.path = _flame_at
	_comet.from_time = launch_at - 0.25
	_title.size = LETTERS + Vector2.ONE * MARGIN * 2.0
	if _played_once:
		_warm = WARM_FRAMES
		_jump_to_end()
		return
	_played_once = true
	seek(0.0)


func _process(delta: float) -> void:
	if _warm < WARM_FRAMES:
		_warm += 1
		if _warm == 1:
			_set_dark(1.0)
			_add_menu()
		elif _warm == 2:
			seek(lerpf(menu_at, end_at, 0.5))
		elif _warm == 4:
			seek(glow_at + 0.02)
		elif _warm == WARM_FRAMES:
			_set_dark(0.0)
			seek(0.0)
		return
	seek(_now + minf(delta, 0.1))


func _unhandled_input(event: InputEvent) -> void:
	if _skipping or (_warm == WARM_FRAMES and _now >= menu_at):
		return
	if event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_skip()


func seek(t: float) -> void:
	_now = t
	_place_camera(t)
	_light_island(t)
	_strike(t)
	_burn_flame(t)
	for part: Node3D in [_sky, _sea, _island, _flame, _comet]:
		part.seek(t)
	_crater_light.visible = t > glow_at
	_crater_light.light_energy = _summit.power() * crater_light
	_flame._sparks.visible = t > spark_at and t < launch_at
	_paint_title(t)
	_blend_menu(t)
	var fade := _fade.material as ShaderMaterial
	fade.set_shader_parameter(&"open", smoothstep(spark_at, spark_at + 2.6, t))
	fade.set_shader_parameter(&"middle", _on_screen(_flame.global_position + Vector3.UP * 0.2) if t < launch_at else Vector2.ONE * 0.5)


func _skip() -> void:
	_skipping = true
	var tween := create_tween()
	tween.tween_method(_set_dark, 0.0 if _warm == WARM_FRAMES else 1.0, 1.0, FADE_OUT)
	tween.tween_callback(_jump_to_end)
	tween.tween_method(_set_dark, 1.0, 0.0, FADE_IN)


func _jump_to_end() -> void:
	_warm = WARM_FRAMES
	if _menu == null:
		_add_menu()
	seek(end_at)


func _set_dark(amount: float) -> void:
	(_fade.material as ShaderMaterial).set_shader_parameter(&"dark", amount)


func _place_camera(t: float) -> void:
	var k := lerpf(_ease(swoop.x, swoop.y, t), smoothstep(swoop.x, swoop.y, t), 0.5)
	var place := from_place.bezier_interpolate(from_pull, to_pull, to_place, k)
	place += _creep(t) * (1.0 - k)
	var look := (from_look + _creep(t)).lerp(to_look, k)
	var wave := TAU * maxf(t - swoop.y + 1.5, 0.0) / drift_time
	place += drift * Vector3(sin(wave - PI * 0.5) + 1.0, sin(wave * 0.7 - PI * 0.5) + 1.0, 0.0) * 0.5
	_camera.global_transform = Transform3D(Basis.looking_at(look - place), place)
	_camera.fov = lerpf(from_fov, to_fov, k)


func _light_island(t: float) -> void:
	var clear := smoothstep(fog_at.x, fog_at.y, t)
	_sky.haze_to = lerpf(fog_from, fog_to, pow(clear, 2.2))
	_island.visible = clear > 0.0
	var part := smoothstep(fog_at.x - 0.2, fog_at.y + 0.5, t)
	_fog.visible = part < 1.0
	_fog_look.set_shader_parameter(&"open", part)
	_fog_look.set_shader_parameter(&"clock", t)
	for index in lit_at.size():
		_island.get_node("Shrine%d" % (index + 1)).lit = smoothstep(lit_at[index], lit_at[index] + lit_time, t)
	var since := t - glow_at
	_summit.glow = smoothstep(0.0, 0.5, since) * (1.15 + 0.8 * exp(-maxf(since - 0.4, 0.0) * 2.0))


func _strike(t: float) -> void:
	var first: float = _sky.flicker(t - glow_at)
	var second: float = _sky.flicker(t - burn_at)
	_sky.flash(maxf(first * 0.9, second * 0.75))
	if t < burn_at:
		_sky.bolt(first_bolt[0], first_bolt[1], 11, first)
	else:
		_sky.bolt(second_bolt[0], second_bolt[1], 5, second)


func _burn_flame(t: float) -> void:
	var catch := smoothstep(0.0, 0.25, t - spark_at) * 0.4 + smoothstep(0.55, 1.0, t - spark_at) * 0.6
	_flame.strength = catch * (1.0 - smoothstep(glow_at - 0.05, glow_at + 0.1, t))
	_flame.red = smoothstep(red_at.x, red_at.y, t)
	var away := _camera.global_position.distance_to(_flame_at(t))
	var big := sqrt(1.0 + pow(away * 0.055, 2.0)) * (1.0 + 0.7 * smoothstep(red_at.x, glow_at, t))
	_flame.scale = Vector3.ONE * big
	_flame.light_range = 14.0 + 6.0 * (big - 1.0)
	var over_sea := smoothstep(launch_at, launch_at + 0.2, t) * (1.0 - smoothstep(lit_at[0] - 0.6, lit_at[0], t))
	_flame.light_energy = 3.0 * pow(big, 1.35) * (1.0 - over_sea)
	_sea_glow.position = _flame_at(t)
	_sea_glow.strength = _flame.strength * (1.0 - smoothstep(launch_at, launch_at + 0.3, t))
	_sea_glow.color = _flame.tone()
	_comet.strength = catch * (1.0 - smoothstep(glow_at + 0.1, glow_at + 0.5, t))
	_comet.tint({&"core": _flame._tint(&"core"), &"flame": _flame._tint(&"flame"), &"fringe": _flame._tint(&"fringe")})


func _paint_title(t: float) -> void:
	_title.visible = t >= write_at.x and t < end_at
	if not _title.visible:
		return
	var look := _title.material as ShaderMaterial
	var flare := smoothstep(burn_at, burn_at + 0.45, t)
	var calm := smoothstep(menu_at, end_at - 0.15, t)
	look.set_shader_parameter(&"clock", t)
	look.set_shader_parameter(&"write", clampf(inverse_lerp(write_at.x, write_at.y, t), 0.0, 1.0))
	look.set_shader_parameter(&"fire", flare * (1.0 - calm))
	look.set_shader_parameter(&"ember", flare * (1.0 - smoothstep(menu_at, end_at - 0.3, t)))
	look.set_shader_parameter(&"shade", 1.0 - calm)
	var size := lerpf(title_size * (1.0 + 0.04 * smoothstep(write_at.x, menu_at, t)), 1.0, _ease(menu_at + 0.05, end_at - 0.05, t))
	var middle := _ui.get_viewport().get_visible_rect().size * title_place
	if t >= menu_at:
		var place := _menu_title.global_position + _menu_title.get_character_bounds(0).position + LETTERS * 0.5
		middle = middle.lerp(place, _ease(menu_at + 0.05, end_at - 0.05, t))
	_title.scale = Vector2.ONE * size
	_title.position = middle - (LETTERS * 0.5 + Vector2.ONE * MARGIN) * size


func _add_menu() -> void:
	_menu = MENU_SCENE.instantiate()
	_menu.hide()
	_menu.process_mode = PROCESS_MODE_DISABLED
	_ui.add_child(_menu)
	_ui.move_child(_menu, 0)
	_menu.get_node("Background").hide()
	_main = _menu.get_node("Main")
	_menu_title = _menu.get_node("Main/Column/Title")
	_menu_music = _menu.get_node("MenuMusic")
	var blur: ColorRect = _menu.get_node("Blur")
	_blur = blur.material.duplicate()
	blur.material = _blur
	for key: StringName in [&"blur", &"brightness", &"saturation"]:
		_blur_end[key] = _blur.get_shader_parameter(key)
	_menu_music.stop()


func _blend_menu(t: float) -> void:
	if _menu == null:
		return
	if _menu.visible != (t >= menu_at):
		_menu.visible = t >= menu_at
		_menu.process_mode = PROCESS_MODE_INHERIT if _menu.visible else PROCESS_MODE_DISABLED
	if _menu_music.playing != (_menu.visible and _warm == WARM_FRAMES):
		_menu_music.playing = not _menu_music.playing
	var k := smoothstep(menu_at, end_at, t)
	_blur.set_shader_parameter(&"blur", lerpf(0.0, _blur_end[&"blur"], k))
	_blur.set_shader_parameter(&"brightness", lerpf(1.0, _blur_end[&"brightness"], k))
	_blur.set_shader_parameter(&"saturation", lerpf(1.0, _blur_end[&"saturation"], k))
	_main.modulate.a = smoothstep(lerpf(menu_at, end_at, 0.4), end_at, t)
	_menu_title.modulate.a = 1.0 if t >= end_at else 0.0
	_menu_music.volume_db = lerpf(-40.0, 0.0, k)
	if t < end_at:
		_music.volume_db = lerpf(0.0, -40.0, k)
	elif _music.playing:
		_music.stop()


func _creep(t: float) -> Vector3:
	var since := maxf(t - spark_at - 0.9, 0.0)
	return Vector3(0.3, 0.0, -1.0) * 7.0 * (since - 1.2 * (1.0 - exp(-since / 1.2)))


func _plan_flame() -> void:
	_add_key(launch_at - 0.6, _drift_at(launch_at - 0.6))
	_add_key(launch_at, _drift_at(launch_at))
	_add_key(lerpf(launch_at, lit_at[0], 0.28), Vector3(45.0, 30.0, 780.0))
	_add_key(lerpf(launch_at, lit_at[0], 0.62), Vector3(120.0, 78.0, 590.0))
	for index in lit_at.size():
		var gate: Node3D = _island.get_node("Shrine%d" % (index + 1))
		if index == 4:
			_add_key(lerpf(lit_at[3], lit_at[4], 0.45), Vector3(330.0, 132.0, 200.0))
		_add_key(lit_at[index], gate.position + Vector3(0.0, 14.0 if index < 4 else 62.0, 4.0))
	_add_key(red_at.x, Vector3(300.0, 124.0, 98.0))
	_add_key(red_at.y - 0.1, Vector3(311.0, 131.0, 94.0))
	_add_key(glow_at + 0.1, Vector3(313.0, 84.0, 76.0))
	_add_key(glow_at + 0.5, Vector3(313.0, 62.0, 73.0))


func _add_key(t: float, place: Vector3) -> void:
	_times.append(t)
	_places.append(place)


func _drift_at(t: float) -> Vector3:
	return from_place + Vector3(0.15 + sin(t * 0.9) * 0.35, 0.1 + sin(t * 1.7) * 0.12, -5.2) + _creep(t)


func _flame_at(t: float) -> Vector3:
	if t <= launch_at:
		return _drift_at(t)
	var at := 1
	while at < _times.size() - 3 and t > _times[at + 1]:
		at += 1
	var from := _times[at]
	var k := clampf(inverse_lerp(from, _times[at + 1], t), 0.0, 1.0)
	return _places[at].cubic_interpolate_in_time(_places[at + 1], _places[at - 1], _places[at + 2], k, _times[at + 1] - from, _times[at - 1] - from, _times[at + 2] - from)


func _ease(from: float, to: float, t: float) -> float:
	var k := clampf(inverse_lerp(from, to, t), 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)


func _on_screen(place: Vector3) -> Vector2:
	return _camera.unproject_position(place) / get_viewport().get_visible_rect().size
