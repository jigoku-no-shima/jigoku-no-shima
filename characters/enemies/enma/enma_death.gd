extends Node3D

signal finished

const SLOW_SCALE := 0.2
const SLOW_HOLD := 0.55
const SLOW_EASE := 0.35
const LAND_AT := 3.05
const WALL_AT := 3.5
const EMBERS_AT := 3.6
const SKY_AT := 3.9
const BODY_GONE_AT := 4.5
const POPUPS_AT := 7.0
const EMBERS_STOP_AT := 9.0
const SKY_FADE_AT := 11.0
const END_AT := 19.0
const FALL_LENGTH := 3.0
const SHAKE := 0.55
const SHAKE_SECONDS := 1.6
const LAVA_REACH := 22.0
const SKY_BRIGHT := {
	&"sky_top": Color(1.0, 0.62, 0.36),
	&"sky_horizon": Color(1.5, 1.05, 0.6),
	&"fog_density": 0.002,
	&"fog_on_sky": 0.1,
}
const DAWN_ENERGY := 0.6
const GLOW_BOOST := 2.5
const HOT := Color(1.0, 0.85, 0.45)
const EMBER := Color(1.0, 0.32, 0.05)

var _boss: Boss
var _barrier: ArenaBarrier
var _mood: Node
var _sky_rest: Dictionary = {}
var _lava: Array[MeshInstance3D] = []
var _glows: Dictionary[OmniLight3D, float] = {}
var _dawn: DirectionalLight3D
var _rising: GPUParticles3D
var _burst: GPUParticles3D
var _camera: Camera3D
var _slow := false
var _slow_time := 0.0
var _last_scale := 1.0

static func play(boss: Boss) -> void:
	var death := new()
	death.name = &"EnmaDeath"
	death._boss = boss
	boss.get_parent().add_child(death)

func _ready() -> void:
	_barrier = _boss.arena.get_node_or_null(^"Barrier") as ArenaBarrier if _boss.arena != null else null
	global_position = _barrier.global_position if _barrier != null else _boss.global_position
	Missions.set_process(false)
	_hold_wall()
	_find_summit()
	_dawn = _make_dawn()
	_rising = _make_embers(LAVA_REACH, 420, 6.0, Vector2(1.5, 4.5))
	_burst = _make_embers(2.6, 160, 3.0, Vector2(1.5, 6.0))
	_burst.one_shot = true
	_burst.explosiveness = 0.85
	_burst.global_position = _body_center()
	_last_scale = Engine.time_scale
	_slow = true
	Engine.time_scale = SLOW_SCALE
	_at(LAND_AT, _land)
	_at(WALL_AT, _release_wall)
	_at(EMBERS_AT, _rising.set_emitting.bind(true))
	_at(BODY_GONE_AT, _burst.restart)
	_at(POPUPS_AT, Missions.set_process.bind(true))
	_at(EMBERS_STOP_AT, _rising.set_emitting.bind(false))
	_at(END_AT, _finish)
	_fade(_set_sky, 0.0, 1.0, SKY_AT, 2.5)
	_fade(_set_sky, 1.0, 0.0, SKY_FADE_AT, END_AT - SKY_FADE_AT - 0.2)

func _process(delta: float) -> void:
	if not _slow:
		return
	_slow_time += delta / _last_scale
	if _slow_time >= SLOW_HOLD + SLOW_EASE:
		_end_slow()
		return
	Engine.time_scale = lerpf(SLOW_SCALE, 1.0, smoothstep(SLOW_HOLD, SLOW_HOLD + SLOW_EASE, _slow_time))
	_last_scale = Engine.time_scale

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_DISABLED:
		_end_slow()

func _exit_tree() -> void:
	_end_slow()
	Missions.set_process(true)
	_release_wall()
	_set_sky(0.0)
	_set_lava(0.0)
	_steady_camera()

func _end_slow() -> void:
	if _slow:
		_slow = false
		Engine.time_scale = 1.0

func _at(seconds: float, step: Callable) -> void:
	create_tween().tween_callback(step).set_delay(seconds)

func _fade(step: Callable, from: float, to: float, delay: float, seconds: float) -> void:
	create_tween().tween_method(step, from, to, seconds).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _finish() -> void:
	finished.emit()
	queue_free()

func _hold_wall() -> void:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if _barrier == null or not _barrier.is_up() or (cutscene != null and cutscene.is_waiting()):
		_barrier = null
		return
	_barrier.set_physics_process(false)

func _release_wall() -> void:
	if is_instance_valid(_barrier):
		_barrier.set_physics_process(true)
	_barrier = null

func _find_summit() -> void:
	_mood = get_node_or_null(^"../Mood")
	if _mood != null:
		for property: StringName in SKY_BRIGHT:
			_sky_rest[property] = _mood.get(property)
	var lava := get_node_or_null(^"../Lava")
	if lava == null:
		return
	for child in lava.get_children():
		if child is MeshInstance3D:
			_lava.append(child)
		elif child is OmniLight3D:
			_glows[child as OmniLight3D] = (child as OmniLight3D).light_energy

func _body_center() -> Vector3:
	return _boss.global_position + _boss.global_basis.z * FALL_LENGTH + Vector3.UP * 0.5

func _land() -> void:
	_shake()
	GroundBurst.spawn(get_parent(), _burst.global_position - Vector3.UP * 0.4, 3.6, 0.0, 2.6)
	_fade(_set_lava, 0.0, 1.0, 0.0, 0.5)
	_fade(_set_lava, 1.0, 0.0, 1.6, 5.0)

func _shake() -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return
	var tween := create_tween()
	tween.tween_method(_shake_step, 1.0, 0.0, SHAKE_SECONDS)
	tween.tween_callback(_steady_camera)

func _shake_step(left: float) -> void:
	if is_instance_valid(_camera):
		_camera.v_offset = randf_range(-1.0, 1.0) * SHAKE * left * left

func _steady_camera() -> void:
	if is_instance_valid(_camera):
		_camera.v_offset = 0.0
	_camera = null

func _set_lava(amount: float) -> void:
	for mesh in _lava:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(&"flare", amount)
	for glow in _glows:
		if is_instance_valid(glow):
			glow.light_energy = _glows[glow] * (1.0 + GLOW_BOOST * amount)

func _set_sky(amount: float) -> void:
	_dawn.light_energy = DAWN_ENERGY * amount
	_dawn.visible = amount > 0.0
	if not is_instance_valid(_mood):
		return
	for property: StringName in _sky_rest:
		_mood.set(property, lerp(_sky_rest[property], SKY_BRIGHT[property], amount))
	_mood.set(&"_written", -1.0)

func _make_dawn() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 0.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	light.rotation_degrees = Vector3(-65.0, 30.0, 0.0)
	light.visible = false
	add_child(light)
	return light

func _make_embers(reach: float, amount: int, lifetime: float, speed: Vector2) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_radius = reach
	motion.emission_ring_inner_radius = 0.0
	motion.emission_ring_height = 0.6
	motion.direction = Vector3.UP
	motion.spread = 18.0
	motion.initial_velocity_min = speed.x
	motion.initial_velocity_max = speed.y
	motion.gravity = Vector3(0.0, 0.5, 0.0)
	motion.damping_min = 0.1
	motion.damping_max = 0.5
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.6
	motion.turbulence_noise_scale = 4.0
	motion.scale_min = 0.4
	motion.scale_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(HOT, 0.0), HOT, EMBER, Color(EMBER, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(1.8, 1.8, 1.8)
	look.albedo_texture = GroundBurst._soft_dot()
	look.disable_fog = true
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.24
	dot.material = look
	var embers := GPUParticles3D.new()
	embers.process_material = motion
	embers.draw_pass_1 = dot
	embers.amount = amount
	embers.lifetime = lifetime
	embers.emitting = false
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.visibility_aabb = AABB(Vector3(-reach - 6.0, -4.0, -reach - 6.0), Vector3(reach * 2.0 + 12.0, 44.0, reach * 2.0 + 12.0))
	add_child(embers)
	return embers
