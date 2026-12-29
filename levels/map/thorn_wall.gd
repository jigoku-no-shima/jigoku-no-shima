## Blocks a path until a mission is done, then unweaves in a cutscene and disappears with everything under it
extends Node3D

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Weave := preload("res://levels/map/thorn_weave.gd")
const RING := preload("res://characters/enemies/onibi/spirit_burst.gdshader")
const VINES := preload("res://levels/map/thorn_vines.gdshader")
const SIGIL := preload("res://levels/map/thorn_sigil.gdshader")
const SHAFTS := preload("res://levels/map/thorn_shafts.gdshader")
const GATHER_SOUND := preload("res://assets/sfx/world/thorn_gather.wav")
const BURST_SOUND := preload("res://assets/sfx/world/thorn_burst.wav")
const GLOW := Color(0.5, 1.0, 0.3)
const HOT := Color(0.9, 1.0, 0.72)
const SUN := Color(0.97, 1.0, 0.78)
const LEAF := Color(0.36, 0.5, 0.18)
const LEAF_DRY := Color(0.6, 0.52, 0.24)
const PETAL := Color(1.0, 0.86, 0.84)
const DUST := Color(0.45, 0.38, 0.28, 0.28)
const AREA := AABB(Vector3(-14.0, -8.0, -14.0), Vector3(28.0, 24.0, 28.0))

## Mission that clears this wall when complete
@export var removed_by_mission: StringName = &""
@export var gather_seconds: float = 1.9
@export var strain_seconds: float = 0.9
@export var peel_seconds: float = 2.2
@export var reveal_seconds: float = 1.0
@export var linger_seconds: float = 2.5

@onready var _shot: Marker3D = $Shot

var _armed := false
var _breaking := false
var _clumps: Array[CollisionObject3D] = []
var _middle := Vector3.ZERO
var _along := Vector3.RIGHT
var _half := 1.0

func _ready() -> void:
	Missions.changed.connect(_check)
	_arm.call_deferred()

func _cleared() -> bool:
	return removed_by_mission != &"" and Missions.is_done(removed_by_mission)

func _arm() -> void:
	if _cleared():
		queue_free()
		return
	_armed = true

func _check() -> void:
	if _breaking or not _cleared():
		return
	if not _armed:
		queue_free()
		return
	_breaking = true
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene == null:
		_break_up()
	else:
		cutscene.play(_shot.global_transform, _break_up)

func _break_up() -> float:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_measure()
	var heart := _middle + Vector3.UP * 1.7
	var vines := _look(VINES)
	vines.set_shader_parameter(&"middle", heart)
	vines.set_shader_parameter(&"along", _along)
	_weave(vines)
	var sigil := _look(SIGIL)
	var disc := _card(Vector2.ONE * 4.2, sigil, heart + _front() * 1.5)
	var shafts := _look(SHAFTS)
	for i in 2:
		_card(Vector2(9.0, 11.0), shafts, _middle + _front() * (1.0 - i * 3.0) + Vector3.UP * 4.0).rotate(_front(), 0.32)
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = 0.0
	light.omni_range = 11.0
	add_child(light)
	light.global_position = heart + _front() * 2.0
	var pool := _pool()
	var motes := _motes()
	_play_sound(GATHER_SOUND)

	var strain := gather_seconds
	var burst := strain + strain_seconds
	var open := burst + peel_seconds
	var end := open + reveal_seconds
	var tween := create_tween().set_parallel()
	tween.tween_method(_dial.bind(vines, &"sap"), 0.0, 1.0, burst - 0.3)
	_fade(tween, vines, &"strain", 0.0, 1.0, strain_seconds + 0.6, strain - 0.6)
	_fade(tween, vines, &"knot", 0.0, 1.6, strain_seconds + 0.3, strain - 0.3)
	_fade(tween, vines, &"knot", 1.6, 0.0, 0.7, burst)
	tween.tween_method(_dial.bind(vines, &"peel"), 0.0, 1.0, peel_seconds).set_delay(burst)
	_fade(tween, sigil, &"strength", 0.0, 1.0, 0.5, strain - 1.0)
	_fade(tween, sigil, &"shown", 0.0, 1.0, 1.3, strain - 1.0)
	_fade(tween, sigil, &"strength", 1.0, 0.0, 0.55, burst)
	tween.tween_property(disc, ^"scale", Vector3.ONE * 0.82, strain_seconds).set_delay(strain).set_trans(Tween.TRANS_SINE)
	tween.tween_property(disc, ^"scale", Vector3.ONE * 2.1, 0.55).set_delay(burst).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade(tween, shafts, &"strength", 0.0, 0.33, 1.6, burst + 0.8)
	_fade(tween, shafts, &"strength", 0.33, 0.0, linger_seconds, end)
	tween.tween_property(pool, ^"emission_energy", 0.3, gather_seconds)
	tween.tween_property(pool, ^"emission_energy", 0.0, 1.2).set_delay(burst + 0.3)
	tween.tween_property(light, ^"light_energy", 0.8, burst)
	tween.tween_property(light, ^"light_energy", 3.5, 0.12).set_delay(burst)
	tween.tween_property(light, ^"light_energy", 1.9, 1.0).set_delay(burst + 0.12)
	tween.tween_property(light, ^"light_color", SUN, 1.4).set_delay(burst + 0.3)
	tween.tween_property(light, ^"light_energy", 0.0, linger_seconds).set_delay(end)
	tween.tween_callback(_shake.bind(0.025, strain_seconds)).set_delay(strain)
	tween.tween_callback(_snap.bind(motes, heart)).set_delay(burst)
	for clump in _clumps:
		var far := absf((clump.global_position - _middle).dot(_along)) / _half
		tween.tween_callback(_loosen.bind(clump.global_position)).set_delay(burst + 0.15 + far * peel_seconds * 0.55)
	tween.tween_callback(_unblock).set_delay(open)
	tween.tween_callback(queue_free).set_delay(end + linger_seconds)
	return end

func _measure() -> void:
	var low := INF
	for child in get_children():
		var clump := child as CollisionObject3D
		if clump != null:
			_clumps.append(clump)
			_middle += clump.global_position
			low = minf(low, clump.global_position.y)
	_middle /= _clumps.size()
	_middle.y = low
	_along = Vector3(_shot.global_basis.x.x, 0.0, _shot.global_basis.x.z).normalized()
	for clump in _clumps:
		_half = maxf(_half, absf((clump.global_position - _middle).dot(_along)))

func _weave(look: Material) -> void:
	var weave := Weave.new()
	weave.middle = _middle
	weave.along = _along
	weave.half = _half
	for clump in _clumps:
		weave.add(clump)
	add_child(weave.build(look))

func _front() -> Vector3:
	return _along.cross(Vector3.UP)

func _unblock() -> void:
	for clump in _clumps:
		clump.collision_layer = 0
		clump.collision_mask = 0

func _snap(motes: GPUParticles3D, heart: Vector3) -> void:
	motes.emitting = false
	_play_sound(BURST_SOUND)
	_shake(0.09, 0.7)
	var ring := _look(RING)
	ring.set_shader_parameter(&"color", GLOW.darkened(0.3))
	ring.set_shader_parameter(&"hot", HOT.darkened(0.45))
	ring.set_shader_parameter(&"push", 1.5)
	ring.set_shader_parameter(&"seed", 7.0)
	var flash := _card(Vector2.ONE * 7.0, ring, heart)
	var tween := create_tween()
	_fade(tween, ring, &"progress", 0.3, 1.0, 0.6, 0.0)
	tween.tween_callback(flash.queue_free)
	var sparks := _sparks(70, 1.6, 0.12)
	var motion := sparks.process_material as ParticleProcessMaterial
	motion.emission_sphere_radius = 0.6
	motion.spread = 180.0
	motion.initial_velocity_min = 2.0
	motion.initial_velocity_max = 7.0
	motion.damping_min = 3.0
	motion.damping_max = 5.0
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	_spawn(sparks, heart + _front() * 0.8)
	var petals := _drift(110, 3.5, PETAL, LEAF.lerp(HOT, 0.5), Vector2(0.2, 0.13), Vector3(3.5, 1.5, 3.5), Vector3(0.1, -0.3, 0.15))
	var fall := petals.process_material as ParticleProcessMaterial
	fall.direction = Vector3.DOWN
	fall.initial_velocity_min = 1.2
	fall.initial_velocity_max = 2.4
	_spawn(petals, _middle + _front() + Vector3.UP * 5.0)
	create_tween().tween_callback(petals.set_emitting.bind(false)).set_delay(peel_seconds)

func _loosen(at: Vector3) -> void:
	var leaves := _drift(46, 2.4, LEAF, LEAF_DRY, Vector2(0.26, 0.15), Vector3(1.4, 0.8, 1.4), Vector3.DOWN * 2.0)
	var motion := leaves.process_material as ParticleProcessMaterial
	motion.direction = Vector3.UP
	motion.spread = 70.0
	motion.initial_velocity_min = 1.5
	motion.initial_velocity_max = 4.0
	leaves.one_shot = true
	leaves.explosiveness = 0.9
	_spawn(leaves, at + Vector3.UP * 1.2)
	var dust := _drift(12, 2.4, DUST, DUST, Vector2.ONE * 1.8, Vector3(1.8, 0.3, 1.8), Vector3.UP * 0.3)
	dust.one_shot = true
	dust.explosiveness = 0.8
	_spawn(dust, at + Vector3.UP * 0.3)

func _motes() -> GPUParticles3D:
	var motes := _sparks(80, 2.4, 0.2)
	var motion := motes.process_material as ParticleProcessMaterial
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = _along.abs() * 2.5 + Vector3(1.0, 0.3, 1.0)
	_spawn(motes, _middle + _front() * 2.4 + Vector3.UP * 0.3)
	return motes

func _sparks(amount: int, lifetime: float, size: float) -> GPUParticles3D:
	var sparks := Fx.wisps(amount, lifetime, size, 0.1)
	sparks.visibility_aabb = AREA
	var ramp := ((sparks.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient
	ramp.set_color(0, Color(GLOW, 0.0))
	ramp.set_color(1, Color(HOT, 0.9))
	ramp.set_color(2, Color(GLOW, 0.0))
	return sparks

func _drift(amount: int, lifetime: float, color: Color, other: Color, size: Vector2, area: Vector3, gravity: Vector3) -> GPUParticles3D:
	var drift := GPUParticles3D.new()
	drift.amount = amount
	drift.lifetime = lifetime
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drift.visibility_aabb = AREA
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = area
	motion.gravity = gravity
	motion.damping_min = 0.5
	motion.damping_max = 1.5
	motion.angle_min = -180.0
	motion.angle_max = 180.0
	motion.angular_velocity_min = -120.0
	motion.angular_velocity_max = 120.0
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	motion.color_initial_ramp = _ramp([0.0, 1.0], [color, other])
	motion.color_ramp = _ramp([0.0, 0.1, 0.65, 1.0], [Color(Color.WHITE, 0.0), Color.WHITE, Color.WHITE, Color(Color.WHITE, 0.0)])
	drift.process_material = motion
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.albedo_texture = GroundBurst._soft_dot()
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = size.x * 0.8
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.8
	look.distance_fade_max_distance = 2.6
	var card := QuadMesh.new()
	card.size = size
	card.material = look
	drift.draw_pass_1 = card
	return drift

func _ramp(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture1D:
	var texture := GradientTexture1D.new()
	texture.gradient = Gradient.new()
	texture.gradient.offsets = offsets
	texture.gradient.colors = colors
	return texture

func _spawn(particles: GPUParticles3D, at: Vector3) -> void:
	add_child(particles)
	particles.global_position = at
	particles.restart()

func _pool() -> Decal:
	var glow := GroundBurst._soft_dot() as GradientTexture2D
	glow.gradient.set_color(0, GLOW)
	glow.gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var pool := Decal.new()
	pool.texture_emission = glow
	pool.albedo_mix = 0.0
	pool.emission_energy = 0.0
	pool.size = Vector3(_half * 2.4, 6.0, 7.0)
	add_child(pool)
	pool.global_transform = Transform3D(Basis(_along, Vector3.UP, _front()), _middle)
	return pool

func _card(size: Vector2, look: Material, at: Vector3) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = look
	var card := MeshInstance3D.new()
	card.mesh = quad
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)
	card.global_transform = Transform3D(Basis(_along, Vector3.UP, _front()), at)
	return card

func _look(shader: Shader) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	return look

func _fade(tween: Tween, look: ShaderMaterial, uniform: StringName, from: float, to: float, seconds: float, delay: float) -> void:
	tween.tween_method(_dial.bind(look, uniform), from, to, seconds).set_delay(delay).set_trans(Tween.TRANS_SINE)

func _dial(value: float, look: ShaderMaterial, uniform: StringName) -> void:
	look.set_shader_parameter(uniform, value)

func _shake(strength: float, seconds: float) -> void:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene != null:
		cutscene.shake(strength, seconds)

func _play_sound(stream: AudioStream) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.bus = &"SFX"
	sound.unit_size = 20.0
	add_child(sound)
	sound.global_position = _middle
	sound.play()
