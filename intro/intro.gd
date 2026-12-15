extends Node3D

const MENU_SCENE := preload("res://menu/start_menu.tscn")
const MENU_THEME := preload("res://menu/menu_theme.tres")
const TITLE_SIZE := 64           
const MENU_TITLE_SIZE := 46.0    

static var _played_once := false

@export_group("Timing (seconds)")
@export var black_hold := 1.0
@export var cloud_time := 4.0
@export var island_time := 5.0
@export var title_hold := 1.5
@export var menu_blend_time := 1.2

@export_group("Look")
@export var island_material: ShaderMaterial
@export var cloud_peak := 0.65     
@export var cloud_settle := 0.3    
@export var sun_energy := 1.2
@export var title_color := Color(0.9, 0.15, 0.08)
@export var camera_end: Node3D    
@export var look_target: Node3D   

@onready var _clouds: FogVolume = $Clouds
@onready var _island: Node3D = $Island
@onready var _sun: DirectionalLight3D = $Sun
@onready var _camera: Camera3D = $Camera3D
@onready var _ui: CanvasLayer = $UI
@onready var _title: Label = $UI/Title
@onready var _fade: ColorRect = $UI/Fade
@onready var _music: AudioStreamPlayer = get_node_or_null("Music")

var _cloud_mat: ShaderMaterial
var _island_rest_y := 0.0
var _shake := 0.0
var _skipping := false
var _menu: Control
var _timeline: Tween
var _cam_tween: Tween
var _title_tween: Tween

func _ready() -> void:
	_cloud_mat = _clouds.material as ShaderMaterial
	_island_rest_y = _island.position.y
	_apply_island_material(_island)
	_fade.color = Color(0, 0, 0, 0)
	_style_title()

	if _played_once:
		_jump_to_end()
		_reveal_menu(true)
		return
	_played_once = true

	_cloud_mat.set_shader_parameter("coverage", 0.0)
	island_material.set_shader_parameter("progress", 0.0)
	_sun.light_energy = 0.0
	_title.modulate.a = 0.0
	_play()

func _process(delta: float) -> void:
	if look_target:
		_camera.look_at(look_target.global_position)

	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, delta * 2.0)
		var s := _shake * _shake * 0.5
		_camera.h_offset = randf_range(-s, s)
		_camera.v_offset = randf_range(-s, s)

func _unhandled_input(event: InputEvent) -> void:
	if _menu or _skipping:
		return
	if event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_skip()

func _play() -> void:
	var total := black_hold + cloud_time + island_time + title_hold + menu_blend_time

	if camera_end:
		_cam_tween = create_tween()
		_cam_tween.tween_property(_camera, "global_position", camera_end.global_position, total) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_timeline = create_tween()
	var t := _timeline
	t.tween_interval(black_hold)

	t.tween_property(_cloud_mat, "shader_parameter/coverage", cloud_peak, cloud_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_sun, "light_energy", sun_energy, cloud_time)

	t.tween_property(island_material, "shader_parameter/progress", 1.0, island_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_island, "position:y", _island_rest_y, island_time) \
		.from(_island_rest_y - 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_cloud_mat, "shader_parameter/coverage", cloud_settle, island_time)

	t.tween_callback(_drop_title)
	t.tween_interval(title_hold)

	t.tween_callback(_reveal_menu)

func _drop_title() -> void:
	var rest_y := _title.position.y
	_title.pivot_offset = Vector2(_title.size.x * 0.5, _title.size.y) 
	_title.position.y = rest_y - 700.0
	_title.scale = Vector2(1.3, 1.3)
	_title.modulate.a = 1.0

	_title_tween = create_tween()
	var t := _title_tween
	t.tween_property(_title, "position:y", rest_y, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_title, "scale", Vector2.ONE, 0.35)
	t.tween_callback(func() -> void: _shake = 1.0)
	t.tween_property(_title, "scale", Vector2(1.18, 0.78), 0.06)
	t.tween_property(_title, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _reveal_menu(instant := false) -> void:
	_menu = MENU_SCENE.instantiate()
	_ui.add_child(_menu)
	_ui.move_child(_menu, 0)  

	_menu.get_node("Background").hide()

	var blur_rect: ColorRect = _menu.get_node("Blur")
	var blur_mat := blur_rect.material.duplicate() as ShaderMaterial
	blur_rect.material = blur_mat
	var end_blur: float = blur_mat.get_shader_parameter("blur")
	var end_bright: float = blur_mat.get_shader_parameter("brightness")
	var end_sat: float = blur_mat.get_shader_parameter("saturation")

	var main: Control = _menu.get_node("Main")
	var menu_title: Label = _menu.get_node("Main/Column/Title")
	var menu_music: AudioStreamPlayer = _menu.get_node("MenuMusic")

	if instant:
		_title.hide()
		if _music:
			_music.stop()
		return

	blur_mat.set_shader_parameter("blur", 0.0)
	blur_mat.set_shader_parameter("brightness", 1.0)
	blur_mat.set_shader_parameter("saturation", 1.0)
	main.modulate.a = 0.0
	menu_title.modulate.a = 0.0
	menu_music.volume_db = -40.0

	await get_tree().process_frame

	var d := menu_blend_time
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(blur_mat, "shader_parameter/blur", end_blur, d)
	t.tween_property(blur_mat, "shader_parameter/brightness", end_bright, d)
	t.tween_property(blur_mat, "shader_parameter/saturation", end_sat, d)

	var target_scale := menu_title.get_theme_font_size("font_size") / float(TITLE_SIZE)
	var target_center := menu_title.global_position + menu_title.size * 0.5
	_title.pivot_offset = _title.size * 0.5
	t.tween_property(_title, "position", target_center - _title.size * 0.5, d)
	t.tween_property(_title, "scale", Vector2.ONE * target_scale, d)
	t.tween_property(_title, "self_modulate", menu_title.get_theme_color("font_color"), d)
	t.tween_property(_title, "theme_override_constants/outline_size", 0, d)
	t.tween_property(_title, "theme_override_colors/font_shadow_color", Color(0, 0, 0, 0), d)

	t.tween_property(main, "modulate:a", 1.0, d * 0.6).set_delay(d * 0.4)

	t.tween_property(menu_music, "volume_db", 0.0, d)
	if _music:
		t.tween_property(_music, "volume_db", -40.0, d)

	t.chain().tween_callback(func() -> void:
		menu_title.modulate.a = 1.0
		_title.hide()
		if _music:
			_music.stop()
	)

func _skip() -> void:
	_skipping = true
	for tw in [_timeline, _cam_tween, _title_tween]:
		if tw:
			tw.kill()
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.25)
	t.tween_callback(func() -> void:
		_jump_to_end()
		_reveal_menu(true)
	)
	t.tween_property(_fade, "color:a", 0.0, 0.5)

func _jump_to_end() -> void:
	_cloud_mat.set_shader_parameter("coverage", cloud_settle)
	island_material.set_shader_parameter("progress", 1.0)
	_island.position.y = _island_rest_y
	_sun.light_energy = sun_energy
	if camera_end:
		_camera.global_position = camera_end.global_position
	_shake = 0.0
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0

func _apply_island_material(node: Node) -> void:
	if node is MeshInstance3D:
		node.material_override = island_material
	for child in node.get_children():
		_apply_island_material(child)

func _style_title() -> void:
	var menu_font := MENU_THEME.get_font("font", "MenuTitle")
	var font := FontVariation.new()
	if menu_font is FontVariation:
		font.base_font = menu_font.base_font
		font.spacing_glyph = roundi(menu_font.spacing_glyph * TITLE_SIZE / MENU_TITLE_SIZE)
	else:
		font.base_font = menu_font

	_title.text = "JIGOKU NO SHIMA"
	_title.add_theme_font_override("font", font)
	_title.add_theme_font_size_override("font_size", TITLE_SIZE)
	_title.add_theme_color_override("font_color", Color.WHITE)  
	_title.self_modulate = title_color
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 22)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 8)

	_title.reset_size()
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_title.position.y = 70.0
