## Fog over his arena, thin round the player so every mark on the ground stays readable,
## and thin on the line of sight to him, so he always shows as a dark shape against the fog behind him
extends GPUParticles3D

const MIST := preload("res://characters/enemies/mezu/mezu_mist.gdshader")
const LUMPS := preload("res://assets/vfx/smoke_noise.tres")
const COUNT := 150
const NO_PRINTS := 2

var thickness: float = 0.0: set = _set_thickness

var _look := ShaderMaterial.new()
var _tween: Tween
var _world: WorldEnvironment

@onready var _mezu := get_parent() as MezuBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	_look.shader = MIST
	_look.set_shader_parameter(&"lumps", LUMPS)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(7.5, 4.4)
	sheet.material = _look
	draw_pass_1 = sheet
	layers = NO_PRINTS
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_radius = 14.5
	motion.emission_ring_inner_radius = 2.0
	motion.emission_ring_height = 3.4
	motion.direction = Vector3.RIGHT
	motion.spread = 180.0
	motion.flatness = 1.0
	motion.initial_velocity_min = 0.2
	motion.initial_velocity_max = 0.7
	motion.gravity = Vector3.ZERO
	motion.scale_min = 0.7
	motion.scale_max = 1.35
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	process_material = motion
	amount = COUNT
	lifetime = 7.0
	preprocess = 7.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-20.0, -4.0, -20.0), Vector3(40.0, 12.0, 40.0))
	emitting = false
	hide()

func _set_thickness(thick: float) -> void:
	thickness = thick
	_look.set_shader_parameter(&"amount", thick)
	visible = thick > 0.005

func _process(_delta: float) -> void:
	if not visible:
		return
	_look.set_shader_parameter(&"seen_place", _mezu.global_position + Vector3.UP * 1.5)
	var hero := _mezu.get_player()
	if hero != null and _mezu.phase == 2 and not _mezu.in_scene:
		_look.set_shader_parameter(&"calm_place", hero.global_position)
	if not is_instance_valid(_world):
		var found := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		_world = found[0] if not found.is_empty() else null
	if _world != null and _world.environment != null:
		_look.set_shader_parameter(&"brightness", _world.environment.background_energy_multiplier)

func roll(thick: float, seconds: float) -> void:
	global_position = _mezu.arena_center() + Vector3.UP * 1.6
	if not emitting:
		restart()
	emitting = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, ^"thickness", thick, seconds).set_trans(Tween.TRANS_SINE)

func clear(seconds: float) -> void:
	if thickness <= 0.0:
		return
	roll(0.0, seconds)
	_tween.tween_callback(set_emitting.bind(false))

func eye_of_calm(at: Vector3, size: float) -> void:
	_look.set_shader_parameter(&"calm_place", at)
	_look.set_shader_parameter(&"calm_size", size)

func show_him(share: float) -> void:
	_look.set_shader_parameter(&"seen", share)

func blow_away(at: Vector3) -> void:
	var tween := create_tween()
	tween.tween_method(func(size: float) -> void: eye_of_calm(at, size), 1.0, 12.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
