extends Node3D

signal finished

const Spot := preload("res://systems/audio/spot_sound.gd")
const Ash := preload("res://characters/enemies/enma/enma_ash.gd")
const FALL_SOUND := preload("res://assets/sfx/enemies/enma_falls.wav")
const EMBER_SOUND := preload("res://assets/sfx/enemies/enma_embers.wav")
const SLOW_SCALE := 0.2
const SLOW_HOLD := 0.55
const SLOW_EASE := 0.35
const LAND_AT := 2.0
const WALL_AT := 3.5
const EMBERS_AT := 3.6
const SKY_AT := 3.9
const BODY_GONE_AT := 6.3
const POPUPS_AT := 8.8
const EMBERS_STOP_AT := 9.0
const SKY_FADE_AT := 11.0
const END_AT := 19.0
const SHAKE := 0.4
const SHAKE_SECONDS := 1.6
const LAVA_REACH := 22.0
const FILM_ENDS_AT := 10.4
const HOME := 0.7
const MELT := 0.35
const STANDS_INTO := 0.3
const LOOKS_AT_LYING := 1.1
const HERO_AWAY: Array[float] = [6.8, 5.8, 4.8]
const HERO_ASIDE := 46.0
const TURNS: Array[float] = [24.0, -24.0, 48.0, -48.0, 75.0, -75.0, 105.0, -105.0, 140.0, -140.0, 180.0]
const ROOM := 11.4
const FARTHEST := 8.6
const EYES: Array[Vector4] = [Vector4(0.0, 0.0, 8.6, 1.5), Vector4(1.9, 3.0, 7.6, 1.0), Vector4(3.0, 9.0, 6.4, 1.6), Vector4(4.3, 14.0, 5.7, 1.7), Vector4(5.3, 20.0, 5.4, 1.4), Vector4(6.7, 27.0, 5.6, 1.2)]
const LOOKS: Array[Vector2] = [Vector2(0.0, 3.2), Vector2(1.6, 3.0), Vector2(2.3, 2.5), Vector2(3.1, 2.7), Vector2(4.3, 3.2), Vector2(5.4, 3.4), Vector2(6.6, 2.0)]
const TO_CROWN := Vector2(6.1, 7.6)
const TO_SKY := Vector2(8.3, 9.7)
const SKY_UP := 2.6
const CROWN_EYE := Vector2(2.7, 0.75)
const SKY_BRIGHT := {
	&"sky_top": Color(1.0, 0.62, 0.36),
	&"sky_horizon": Color(1.5, 1.05, 0.6),
	&"fog_density": 0.002,
	&"fog_on_sky": 0.1,
}
const DAWN_ENERGY := 0.6
const GLOW_BOOST := 2.5
const HOT := Color(1.0, 0.66, 0.26)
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
var _cutscene: Cutscene
var _player: Player
var _ash: Ash
var _time := 0.0
var _carried: Array = []
var _falls := false
var _filming := false
var _asked := false
var _went_home := false
var _turn := 0.0
var _side := 1.0
var _near := 1.0
var _here: Transform3D
var _rise := 0.0
var _rises := 0.0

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
	_burst.global_position = _boss.global_position + Vector3.UP * 0.5
	_last_scale = Engine.time_scale
	_slow = true
	Engine.time_scale = SLOW_SCALE
	_find_scene()
	if _cutscene == null or not (_boss as EnmaBoss).is_down():
		_fall()

func _fall() -> void:
	if _falls:
		return
	_falls = true
	if not is_instance_valid(_boss):
		_finish()
		return
	(_boss as EnmaBoss).start_dying(STANDS_INTO if _rise > 0.0 else 0.0)
	_ash = Ash.new()
	_ash.begin(_boss)
	_at(LAND_AT, _land)
	_at(WALL_AT, _release_wall)
	_at(EMBERS_AT, _rising.set_emitting.bind(true))
	_at(Ash.CRUMBLE.x, _sound.bind(EMBER_SOUND))
	_at(BODY_GONE_AT, _burst.restart)
	_at(BODY_GONE_AT, _remove_body)
	if _cutscene == null:
		_at(POPUPS_AT, Missions.set_process.bind(true))
	_at(EMBERS_STOP_AT, _rising.set_emitting.bind(false))
	_at(END_AT, _finish)
	_fade(_set_sky, 0.0, 1.0, SKY_AT, 2.5)
	_fade(_set_sky, 1.0, 0.0, SKY_FADE_AT, END_AT - SKY_FADE_AT - 0.2)

func _find_scene() -> void:
	_player = _boss.get_player() as Player
	_cutscene = get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if _player == null or not _player.is_alive() or (_cutscene != null and _cutscene.is_playing()):
		_cutscene = null
	if _cutscene != null:
		_player.stats.died.connect(_leave_it, CONNECT_ONE_SHOT)

func _leave_it() -> void:
	if _filming or _cutscene == null:
		return
	_cutscene.cancel(_film)
	_cutscene = null
	_fall()
	_at(maxf(POPUPS_AT - _time, 0.01), Missions.set_process.bind(true))

func _film() -> float:
	_here = Transform3D(Basis(Vector3.UP, _boss.global_rotation.y), _boss.global_position)
	_rise = (_boss as EnmaBoss).seconds_to_stand()
	_rises = _rise
	if _rise <= 0.0:
		_fall()
	_filming = true
	_cutscene.finished.connect(_film_over, CONNECT_ONE_SHOT)
	_boss._update_fight_music()
	_keep_going(true)
	for node in get_parent().get_children():
		_carry_on(node)
	get_parent().child_entered_tree.connect(_carry_on)
	_choose_view()
	_cutscene.cross_to(_view(_time), MELT)
	return FILM_ENDS_AT - _time + _rise

func _keep_going(on: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	for node in [self, _ash, _boss, _mood, _barrier] + _carried:
		if is_instance_valid(node):
			node.process_mode = mode

func _carry_on(node: Node) -> void:
	if node.owner == null and not node is CollisionObject3D:
		node.process_mode = Node.PROCESS_MODE_ALWAYS
		_carried.append(node)

func _choose_view() -> void:
	var middle := _boss.global_position
	if _boss.arena != null:
		middle = (_boss as EnmaBoss).arena_center()
	var best := INF
	for near: float in [1.0, 0.85]:
		for turn in TURNS:
			for side: float in [signf(turn), -signf(turn)]:
				var most := 0.0
				for spot: Vector3 in [_around(turn, FARTHEST * near), _around(turn + side * EYES[-1].y, EYES[-1].z * near), _around(turn + side * HERO_ASIDE, HERO_AWAY[-1])]:
					most = maxf(most, Vector2(spot.x - middle.x, spot.z - middle.z).length())
				if most < best:
					best = most
					_turn = turn
					_side = side
					_near = near
				if best < ROOM:
					break
			if best < ROOM:
				break
		if best < ROOM:
			break
	var hero := _around(_turn + _side * HERO_ASIDE, HERO_AWAY[-1])
	for away in HERO_AWAY:
		var spot := _around(_turn + _side * HERO_ASIDE, away)
		if Vector2(spot.x - middle.x, spot.z - middle.z).length() < ROOM:
			hero = spot
			break
	_player.velocity = Vector3.ZERO
	_player.lock_on.release()
	_player.global_position = hero + Vector3.UP * 0.05
	_player.reset_physics_interpolation()
	var facing := _player.yaw_toward(_boss.global_position)
	_player.armature.rotation.y = facing
	_player.spring_arm_pivot.rotation.y = facing
	_player.settle_camera()

func _around(degrees: float, away: float) -> Vector3:
	return _here.origin - _here.basis.z.rotated(Vector3.UP, deg_to_rad(degrees)) * away

func _view(t: float) -> Transform3D:
	var eye := EYES[-1]
	var high := LOOKS[-1].y
	for i in range(EYES.size() - 1, 0, -1):
		if t < EYES[i].x:
			eye = EYES[i - 1].lerp(EYES[i], smoothstep(EYES[i - 1].x, EYES[i].x, t))
	for i in range(LOOKS.size() - 1, 0, -1):
		if t < LOOKS[i].x:
			high = lerpf(LOOKS[i - 1].y, LOOKS[i].y, smoothstep(LOOKS[i - 1].x, LOOKS[i].x, t))
	var from := _around(_turn + _side * eye.y, eye.z * _near) + Vector3.UP * eye.w
	if _rise > 0.0:
		high = lerpf(high, LOOKS_AT_LYING, smoothstep(0.0, 0.8, _rises / _rise))
	var at := _here.origin + Vector3.UP * high
	var crown := _ash.crown_place() if _ash != null else Vector3.INF
	var closer := smoothstep(TO_CROWN.x, TO_CROWN.y, t)
	if closer > 0.0 and crown != Vector3.INF:
		var out := ((from - crown) * Vector3(1.0, 0.0, 1.0)).normalized()
		from = from.lerp(crown + out * CROWN_EYE.x + Vector3.UP * CROWN_EYE.y, closer)
		at = at.lerp(crown, closer)
	at += Vector3.UP * SKY_UP * smoothstep(TO_SKY.x, TO_SKY.y, t)
	return Transform3D(Basis.IDENTITY, from).looking_at(at)

func _go_home() -> void:
	_player.settle_camera()
	_cutscene.cross_home(HOME)
	_went_home = true

func _skip_film() -> void:
	_filming = false
	_player.settle_camera()
	_remove_body()
	if is_instance_valid(_ash):
		_ash.queue_free()
	_release_wall()
	_finish()

func _film_over() -> void:
	_filming = false
	if get_parent().child_entered_tree.is_connected(_carry_on):
		get_parent().child_entered_tree.disconnect(_carry_on)
	_keep_going(false)
	Missions.set_process(true)

func _process(delta: float) -> void:
	_time += delta if _falls else 0.0
	if _filming and not _falls:
		_rises -= delta
		if _rises <= 0.0:
			_fall()
	if _filming and not _went_home:
		if _time >= FILM_ENDS_AT - HOME:
			_go_home()
		else:
			_cutscene.aim(_view(_time), 46.0)
	if not _slow:
		if not _asked and _cutscene != null:
			_asked = true
			_cutscene.play_now(_film, _skip_film)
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
	if _cutscene != null:
		_cutscene.cancel(_film)
	_keep_going(false)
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

func _remove_body() -> void:
	if is_instance_valid(_boss):
		_boss.queue_free()

func _sound(sound: AudioStream) -> void:
	Spot.play_at(self, sound, _burst.global_position, 80.0)

func _land() -> void:
	_sound(FALL_SOUND)
	_shake()
	GroundBurst.spawn(get_parent(), _burst.global_position - Vector3.UP * 0.4, 2.6, 0.0, 2.2)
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
	look.albedo_color = Color(1.25, 1.1, 1.0)
	look.albedo_texture = GroundBurst._soft_dot()
	look.disable_fog = true
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.11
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
