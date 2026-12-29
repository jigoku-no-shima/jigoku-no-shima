extends Node3D

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const EYE_HOT := Color(2.2, 2.8, 3.0)
const EYE_GLOW := Color(0.7, 1.1, 1.3)
const FLAME_WIDTH := 0.42
const WINDUP_WIDTH := 0.34
const LEAN_PER_SPEED := 0.2
const MAX_LEAN := 0.8
const COOL_SECONDS := 0.35
const FLASH_SECONDS := 0.08
const DRIFTING := 0.2
const FULL_TRAIL_SPEED := 2.0
const HELPER_WIDTH := 0.26

var model: Node3D
var velocity := Vector3.ZERO
var windup := 0.0

var _body: ShaderMaterial
var _flame: ShaderMaterial
var _eye := StandardMaterial3D.new()
var _eye_glow: StandardMaterial3D
var _eyes: MeshInstance3D
var _eye_middle := Vector3.ZERO
var _glow: MultiMeshInstance3D
var _trail: GPUParticles3D
var _gather: GPUParticles3D
var _lean := Vector3.ZERO
var _flare := 0.0
var _flash_left := 0.0
var _dying := false
var _dying_heat := 0.0
var _dying_rise := 1.0
var _eye_open := 1.0
var _helpers: Array[MultiMeshInstance3D] = []

func _ready() -> void:
	_body = Fx.body_material(-0.115, 0.555)
	_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye.albedo_color = Color.BLACK
	_split_model()
	_flame = Fx.flame_material(FLAME_WIDTH, -0.38, 1.7)
	add_child(Fx.cards(Fx.flame_box(FLAME_WIDTH, -0.38, 1.7), _flame, [Transform3D.IDENTITY]))
	_trail = Fx.wisps(16, 0.8, 0.13, 0.22)
	_trail.amount_ratio = DRIFTING
	add_child(_trail)
	_gather = Fx.wisps(16, 0.45, 0.16, 0.9)
	_gather.local_coords = true
	var pull := _gather.process_material as ParticleProcessMaterial
	pull.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pull.initial_velocity_min = 0.0
	pull.initial_velocity_max = 0.0
	pull.gravity = Vector3.ZERO
	pull.radial_accel_min = -8.0
	pull.radial_accel_max = -6.5
	add_child(_gather)
	_gather.emitting = false
	var small := Fx.flame_material(HELPER_WIDTH, -0.22, 1.0)
	small.set_shader_parameter(&"hot", 1.0)
	small.set_shader_parameter(&"halo_radius", 0.4)
	for i in 2:
		var helper := Fx.cards(Fx.flame_box(HELPER_WIDTH, -0.22, 1.0), small, [Transform3D.IDENTITY])
		helper.visible = false
		add_child(helper)
		_helpers.append(helper)

func _split_model() -> void:
	var source := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var looks: Array[Material] = [_body, source.mesh.surface_get_material(1), _eye]
	for i in looks.size():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.mesh.surface_get_arrays(i))
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = looks[i]
		source.get_parent().add_child(part)
		_eyes = part
	source.visible = false
	var bounds := _eyes.mesh.get_aabb()
	_eye_middle = bounds.get_center()
	_eye_glow = Fx.soft_material()
	_eye_glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_eye_glow.billboard_keep_scale = true
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.2
	var spot := Vector3(_eye_middle.x, bounds.position.y + bounds.size.y * 0.765, bounds.end.z + 0.02)
	var apart := Vector3(bounds.size.x * 0.375, 0.0, 0.0)
	var gleam := Transform3D(Basis.from_scale(Vector3(4.5, 0.16, 1.0)), spot)
	_glow = Fx.cards(dot, _eye_glow, [Transform3D(Basis.IDENTITY, spot - apart), Transform3D(Basis.IDENTITY, spot + apart), gleam])
	_glow.visible = false
	_eyes.add_child(_glow)

func _process(delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_lean = _lean.lerp((flat * LEAN_PER_SPEED).limit_length(MAX_LEAN), 1.0 - exp(-7.0 * delta))
	_flare = maxf(windup, move_toward(_flare, 0.0, delta / COOL_SECONDS))
	_flash_left = maxf(_flash_left - delta, 0.0)
	var gathering := windup > 0.0 and windup < 0.45 and not _dying
	if _gather.emitting != gathering:
		_gather.emitting = gathering
	if not _dying:
		_trail.amount_ratio = clampf(flat.length() / FULL_TRAIL_SPEED, DRIFTING, 1.0)
	var heat := maxf(_flare, _dying_heat)
	_body.set_shader_parameter(&"lean", _lean)
	_body.set_shader_parameter(&"heat", _dying_heat)
	_body.set_shader_parameter(&"shade", _flare)
	_body.set_shader_parameter(&"flash", 1.0 if _flash_left > 0.0 else 0.0)
	_flame.set_shader_parameter(&"lean", _lean)
	_flame.set_shader_parameter(&"hot", heat + _flash_left / FLASH_SECONDS)
	_flame.set_shader_parameter(&"rise", (1.0 + 0.12 * _flare) * _dying_rise)
	_flame.set_shader_parameter(&"width", lerpf(FLAME_WIDTH, WINDUP_WIDTH, windup))
	_light_eyes(smoothstep(0.2, 1.0, _flare))

func _light_eyes(amount: float) -> void:
	_eye.albedo_color = Color.BLACK.lerp(EYE_HOT, amount)
	_eye_glow.albedo_color = Color(EYE_GLOW, amount)
	_glow.visible = amount > 0.01
	var size := (1.0 + 0.3 * amount) * Vector3(1.0, _eye_open, 1.0)
	_eyes.scale = size
	_eyes.position = _eye_middle * (Vector3.ONE - size)

func show_helpers(spots: Array[Vector3], amount: float) -> void:
	for i in _helpers.size():
		_helpers[i].visible = i < spots.size()
		if i < spots.size():
			_helpers[i].global_position = global_position + spots[i]
			_helpers[i].scale = Vector3.ONE * maxf(smoothstep(0.0, 0.35, amount), 0.05)

func hit() -> void:
	_flash_left = FLASH_SECONDS

func die(seconds: float) -> void:
	_dying = true
	_trail.emitting = false
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"_dying_heat", 1.0, seconds * 0.3)
	tween.tween_property(self, ^"_dying_rise", 1.15, seconds * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, ^"_eye_open", 1.5, seconds * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_property(self, ^"_eye_open", 0.05, seconds * 0.4)
	tween.tween_property(self, ^"_dying_rise", 0.8, seconds * 0.7).set_ease(Tween.EASE_IN)
