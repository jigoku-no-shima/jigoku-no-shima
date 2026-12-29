extends Node3D

signal poured
signal finished

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const RAYS := preload("res://levels/map/chest_rays.gdshader")
const RING := preload("res://characters/enemies/onibi/spirit_burst.gdshader")
const Spot := preload("res://systems/audio/spot_sound.gd")
const RATTLE_SOUND := preload("res://assets/sfx/world/chest_rattle.wav")
const LID_SOUND := preload("res://assets/sfx/world/chest_lid.wav")
const PAYOFF_SOUND := preload("res://assets/sfx/world/chest_payoff.wav")
const GOLD := Color(1.0, 0.66, 0.16)
const HOT := Color(1.0, 0.92, 0.66)
const COIN := Color(0.85, 0.48, 0.06)
const OPEN_DEGREES := -100.0
const SWING_DEGREES := -124.0
const CRACK_DEGREES := -11.0
const EYE_GLOW := 0.8
const KNOCKS := 3.0
const KNOCK_DEGREES := 7.0
const RATTLE_SECONDS := 0.6
const CRACK_SECONDS := 0.35
const SWING_SECONDS := 0.16
const SETTLE_SECONDS := 0.4
const LINGER_SECONDS := 0.65
const HANG_SECONDS := 0.5
const HOME_SECONDS := 0.35
const RISE_SECONDS := 0.45
const HOLD_SECONDS := 0.4
const GRAVITY := 7.0
const CRACK_GLOW := 0.15
const BURST_GLOW := 2.2
const LEFT_GLOW := 0.1
const ITEM_SIZE := 0.42

@onready var _model: Node3D = $"../Model"
@onready var _lid: Node3D = $"../Model/chest_lid"
@onready var _eyes: MeshInstance3D = $"../Model/chest_eyes"
@onready var _charm: Node3D = $"../Model/chest_charm"
@onready var _ropes: Array[Node3D] = [$"../Model/chest_rope_l", $"../Model/chest_rope_r"]
@onready var _light: OmniLight3D = $Light

var _rays := ShaderMaterial.new()
var _eye_look: StandardMaterial3D
var _crack: MeshInstance3D
var _motes: GPUParticles3D
var _shimmer: Tween
var _tween: Tween
var _coin := CylinderMesh.new()

func _ready() -> void:
	_eyes.reparent(_lid)
	_charm.reparent(_lid)
	_eye_look = _eyes.mesh.surface_get_material(0).duplicate()
	_eye_look.albedo_color = COIN
	_eye_look.emission = GOLD
	_eyes.material_override = _eye_look
	_rays.shader = RAYS
	_rays.set_shader_parameter(&"seed", randf() * 50.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 1.7)
	quad.center_offset = Vector3(0.0, 0.85, 0.0)
	add_child(_glow_mesh(quad, _rays, Vector3(0.0, 0.24, 0.0)))
	var inside := BoxMesh.new()
	inside.size = Vector3(0.5, 0.1, 0.36)
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = HOT * 1.6
	_crack = _glow_mesh(inside, bright, Vector3(0.0, 0.3, 0.0))
	_crack.hide()
	add_child(_crack)
	_coin.top_radius = 0.045
	_coin.bottom_radius = 0.045
	_coin.height = 0.014
	_coin.radial_segments = 8
	_coin.rings = 0
	var metal := StandardMaterial3D.new()
	metal.albedo_color = COIN
	metal.roughness = 0.45
	metal.emission_enabled = true
	metal.emission = GOLD
	metal.emission_energy_multiplier = 0.35
	_coin.material = metal
	_motes = _dust(6, 2.6, 0.05, Vector3(0.24, 0.02, 0.14))
	_motes.position.y = 0.3
	_motes.amount_ratio = 0.35
	add_child(_motes)
	_shine(0.0)
	_start_shimmer()

func open(to: Node3D, coins: int, item: ItemData, count: int, at_once := false) -> void:
	_shimmer.kill()
	if not at_once:
		Spot.play_at(self, RATTLE_SOUND, global_position)
	_tween = create_tween()
	if not at_once:
		_tween.tween_method(_rattle, 0.0, 1.0, RATTLE_SECONDS)
	_tween.tween_callback(_snap)
	var crack := CRACK_SECONDS * (0.1 if at_once else 1.0)
	_tween.tween_property(_lid, ^"rotation:x", deg_to_rad(CRACK_DEGREES), crack).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.parallel().tween_method(_shine, 0.0, CRACK_GLOW, crack)
	_tween.tween_callback(_pour.bind(to, coins, item, count))
	_tween.tween_property(_lid, ^"rotation:x", deg_to_rad(SWING_DEGREES), SWING_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.parallel().tween_method(_shine, CRACK_GLOW, BURST_GLOW, SWING_SECONDS)
	_tween.tween_property(_lid, ^"rotation:x", deg_to_rad(OPEN_DEGREES), SETTLE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.parallel().tween_method(_shine, BURST_GLOW, LEFT_GLOW, SETTLE_SECONDS + LINGER_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(finished.emit)

func show_open() -> void:
	_shimmer.kill()
	_lid.rotation.x = deg_to_rad(OPEN_DEGREES)
	_hide_seal()
	_motes.amount_ratio = 1.0
	_eye_look.emission_energy_multiplier = EYE_GLOW
	_shine(LEFT_GLOW)

func shut() -> void:
	_tween.kill()
	_crack.hide()
	_shine(0.0)
	create_tween().tween_property(_lid, ^"rotation:x", 0.0, SWING_SECONDS)
	_start_shimmer()

func _start_shimmer() -> void:
	_shimmer = create_tween().set_loops()
	_shimmer.tween_property(_eye_look, ^"emission_energy_multiplier", 1.1, 0.9).set_trans(Tween.TRANS_SINE)
	_shimmer.tween_property(_eye_look, ^"emission_energy_multiplier", 0.1, 1.4).set_trans(Tween.TRANS_SINE)
	_shimmer.tween_interval(1.2)

func _shine(amount: float) -> void:
	_rays.set_shader_parameter(&"strength", amount)
	_light.light_energy = amount * 2.0

func _rattle(progress: float) -> void:
	var knock := pow(absf(sin(progress * PI * KNOCKS)), 2.0) * lerpf(0.45, 1.0, progress)
	_lid.rotation.x = -deg_to_rad(KNOCK_DEGREES) * knock
	_model.rotation.z = sin(progress * TAU * KNOCKS * 2.0) * knock * 0.035
	_model.position.y = knock * 0.025
	_eye_look.emission_energy_multiplier = progress * 5.0

func _snap() -> void:
	_model.transform = Transform3D.IDENTITY
	_crack.show()
	Spot.play_at(self, LID_SOUND, global_position)
	_spray(22, 0.5, 0.09, 2.2, Vector3(0.0, 0.26, 0.24))
	var fall := create_tween().set_parallel()
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		fall.tween_property(_ropes[i], ^"position", Vector3(side * 0.3, -0.15, 0.25), 0.4).as_relative().set_ease(Tween.EASE_IN)
		fall.tween_property(_ropes[i], ^"rotation", Vector3(0.6, side * 1.5, -side * 0.9), 0.4)
		fall.tween_property(_ropes[i], ^"scale", Vector3.ONE * 0.05, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(_charm, ^"position", Vector3(0.12, 0.5, 0.3), 0.45).as_relative().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(_charm, ^"rotation", Vector3(-2.5, 1.2, 1.6), 0.45)
	fall.tween_property(_charm, ^"scale", Vector3.ONE * 0.05, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	fall.chain().tween_callback(_hide_seal)

func _hide_seal() -> void:
	for part: Node3D in [_charm, _ropes[0], _ropes[1]]:
		part.hide()

func _pour(to: Node3D, coins: int, item: ItemData, count: int) -> void:
	poured.emit()
	if not _tween.is_valid():
		return
	_crack.hide()
	Spot.play_at(self, PAYOFF_SOUND, global_position)
	_flash()
	_spray(40, 0.9, 0.11, 3.4, Vector3(0.0, 0.32, 0.0))
	_motes.amount_ratio = 1.0
	_eye_look.emission_energy_multiplier = EYE_GLOW
	if coins > 0:
		for i in clampi(coins / 6, 8, 24):
			_throw_coin(to)
	if item != null:
		for i in count:
			_lift_item(to, item, (i - (count - 1) * 0.5) * ITEM_SIZE * 0.8)

func _throw_coin(to: Node3D) -> void:
	var coin := MeshInstance3D.new()
	coin.mesh = _coin
	coin.top_level = true
	add_child(coin)
	var from := to_global(Vector3(randf_range(-0.18, 0.18), 0.28, randf_range(-0.08, 0.08)))
	var push := Vector3(randf_range(-1.1, 1.1), randf_range(2.2, 3.6), randf_range(-1.1, 1.1))
	var spin := Vector3(randf_range(-14.0, 14.0), randf_range(-6.0, 6.0), randf_range(-14.0, 14.0))
	var seconds := HANG_SECONDS + HOME_SECONDS + randf() * 0.25
	_fly(0.0, coin, to, from, push, spin, seconds)
	var tween := create_tween()
	tween.tween_method(_fly.bind(coin, to, from, push, spin, seconds), 0.0, seconds, seconds)
	tween.tween_callback(coin.queue_free)

func _fly(time: float, coin: Node3D, to: Node3D, from: Vector3, push: Vector3, spin: Vector3, seconds: float) -> void:
	var pull := clampf((time - seconds + HOME_SECONDS) / HOME_SECONDS, 0.0, 1.0)
	coin.global_position = (from + push * time + Vector3.DOWN * GRAVITY * 0.5 * time * time).lerp(_chest_of(to), pull * pull)
	coin.rotation = spin * time
	coin.scale = Vector3.ONE * lerpf(1.0, 0.4, pull * pull)

func _lift_item(to: Node3D, item: ItemData, aside: float) -> void:
	var picture := Sprite3D.new()
	picture.texture = item.icon
	picture.pixel_size = ITEM_SIZE / item.icon.get_width()
	picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	picture.render_priority = 1
	picture.top_level = true
	add_child(picture)
	picture.global_position = global_position + Vector3.UP * 0.25
	picture.scale = Vector3.ONE * 0.2
	var eye := get_viewport().get_camera_3d()
	var side := eye.global_basis.x if eye != null else Vector3.RIGHT
	var tween := create_tween()
	tween.tween_property(picture, ^"global_position", global_position + Vector3.UP * 0.95 + side * aside, RISE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(picture, ^"scale", Vector3.ONE, RISE_SECONDS).set_ease(Tween.EASE_OUT)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_method(_collect.bind(picture, to, global_position + Vector3.UP * 0.95 + side * aside), 0.0, 1.0, HOME_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(picture.queue_free)

func _collect(progress: float, picture: Node3D, to: Node3D, from: Vector3) -> void:
	picture.global_position = from.lerp(_chest_of(to), progress)
	picture.scale = Vector3.ONE * lerpf(1.0, 0.25, progress)

func _chest_of(to: Node3D) -> Vector3:
	return to.global_position + Vector3.UP * 0.55

func _flash() -> void:
	var look := ShaderMaterial.new()
	look.shader = RING
	look.set_shader_parameter(&"color", GOLD.darkened(0.45))
	look.set_shader_parameter(&"hot", HOT.darkened(0.5))
	look.set_shader_parameter(&"seed", randf() * 50.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var ring := _glow_mesh(quad, look, Vector3(0.0, 0.4, 0.0))
	add_child(ring)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: look.set_shader_parameter(&"progress", value), 0.3, 1.0, 0.45)
	tween.tween_callback(ring.queue_free)

func _glow_mesh(mesh: Mesh, look: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = look
	part.position = at
	part.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func _dust(count: int, life: float, size: float, area: Vector3) -> GPUParticles3D:
	var dust := Fx.wisps(count, life, size, 0.1)
	var motion: ParticleProcessMaterial = dust.process_material
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = area
	motion.gravity = Vector3(0.0, 0.08, 0.0)
	var fade: Gradient = (motion.color_ramp as GradientTexture1D).gradient
	fade.set_color(0, Color(GOLD, 0.0))
	fade.set_color(1, Color(HOT, 0.8))
	fade.set_color(2, Color(GOLD, 0.0))
	return dust

func _spray(count: int, life: float, size: float, speed: float, at: Vector3) -> void:
	var spray := _dust(count, life, size, Vector3(0.2, 0.02, 0.08))
	var motion: ParticleProcessMaterial = spray.process_material
	motion.spread = 55.0
	motion.initial_velocity_min = speed * 0.3
	motion.initial_velocity_max = speed
	motion.gravity = Vector3(0.0, -3.0, 0.0)
	motion.damping_min = 1.0
	motion.damping_max = 2.0
	(motion.color_ramp as GradientTexture1D).gradient.set_color(0, Color(HOT, 1.0))
	spray.one_shot = true
	spray.explosiveness = 0.92
	spray.position = at
	spray.finished.connect(spray.queue_free)
	add_child(spray)
