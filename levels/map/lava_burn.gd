extends Node3D

const FadeCover := preload("res://levels/map/fade_cover.gd")
const BurnPose := preload("res://characters/player/burn_pose.gd")
const FLAME := preload("res://assets/vfx/live_fire/small_fire.tres")
const LICKS := 4
const SMOKE := preload("res://assets/vfx/smoke_puff.tres")
const EMBER := preload("res://assets/vfx/ember.tres")
const MOLTEN := preload("res://assets/summit/lava_splash.tres")
const FIRE_COLOR := Color(1.0, 0.42, 0.12)
const FLAMES: Array[Array] = [
	[&"body", 1.0], [&"head", 0.75], [&"upperarm.l", 0.5], [&"upperarm.r", 0.5], [&"lowerarm.l", 0.55], [&"lowerarm.r", 0.55], [&"lowerleg.l", 0.6], [&"lowerleg.r", 0.6],
]
const BITES: Array[float] = [0.05, 0.4, 0.8]
const SINK := 0.4
const RING_TIME := 1.5
const SINK_FROM := 0.5
const BLACK_AT := 1.15
const OUT_TIME := 0.35
const IN_TIME := 0.55
const LIES_FOR := 0.75
const BOSS_WAITS := 1.2
const UNHURT_AFTER := 1.2
const WAITS_IN: Array[StringName] = [&"Chase", &"Attack", &"Move", &"Charge"]

@export var splash_sound: AudioStream = preload("res://assets/sfx/ambience/lava_1.ogg")
@export var sizzle_sound: AudioStream = preload("res://assets/sfx/world/fire_out.wav")
@export var fire_sound: AudioStream = preload("res://assets/sfx/world/fire_small.wav")

var _lava: Node3D
var _player: Player
var _boss: Boss
var _surface: MeshInstance3D
var _level := 0.0
var _bite := 0.0
var _time := 0.0
var _bites := 0
var _dark := false
var _over := false
var _held := false
var _fell_at: Vector3
var _shelf := StaticBody3D.new()
var _pose := BurnPose.new()
var _cover := FadeCover.new()
var _fires: Array[Node3D] = []
var _light := OmniLight3D.new()
var _fire_audio: AudioStreamPlayer
var _item: CarryItem


static func start(lava: Node3D, player: Player, surface: MeshInstance3D, share: float) -> Node3D:
	var burn: Node3D = new()
	burn._lava = lava
	burn._player = player
	burn._surface = surface
	burn._level = surface.global_position.y
	burn._bite = player.stats.get_stat(StatNames.MAX_HEALTH) * share / BITES.size()
	lava.add_child(burn)
	return burn


func _ready() -> void:
	top_level = true
	_fell_at = _player.global_position
	global_position = Vector3(_fell_at.x, _level, _fell_at.z)
	_boss = _find_boss()
	_player.velocity = Vector3.ZERO
	_player.global_position.y = maxf(_fell_at.y, _level - 0.12)
	_player.enter_dialogue()
	_player.stats.died.connect(_on_died)
	_build_shelf()
	add_child(_cover)
	_pose.influence = 0.0
	_player.get_node(^"Armature/Skeleton3D").add_child(_pose)
	create_tween().tween_property(_pose, ^"influence", 1.0, 0.08)
	_light_up()
	_splash()
	_say(splash_sound, 4.0, 0.8)
	_say(sizzle_sound, 0.0, 0.85)
	_fire_audio = _say(fire_sound, 6.0, 1.15)
	_player._kick_camera(Vector3.DOWN, 2.5)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_time += delta
	_player.hurtbox.spare(0.1)
	_hold_boss()
	if _over or _dark:
		return
	_item = _player.held_item if _player.is_holding() else _item
	_shelf.global_position.y = _level - 0.22 - SINK * smoothstep(SINK_FROM, BLACK_AT + OUT_TIME, _time)
	if _bites < BITES.size() and _time >= BITES[_bites]:
		_bites += 1
		_player.stats.take_damage(_bite)
		if not _player.is_alive():
			return
	if _time >= BLACK_AT:
		_dark = true
		_cover.fade_through(OUT_TIME, IN_TIME, _wake).tween_callback(queue_free).set_delay(BOSS_WAITS + UNHURT_AFTER)


func _process(_delta: float) -> void:
	_light.light_energy = 2.2 + 0.5 * sin(_time * 23.0) + 0.4 * sin(_time * 37.0)
	if not _over:
		_light.global_position = _player.global_position + Vector3.UP * 0.8


func _exit_tree() -> void:
	_let_boss_go()


func _wake() -> void:
	var spot: Vector3 = _lava.safe_spot(_fell_at, _boss if _is_fight_on() else null)
	_player.velocity = Vector3.ZERO
	_player.global_position = spot
	var toward := _boss.global_position if _is_fight_on() else spot + (_lava.way_out(spot) as Vector3)
	_player.armature.rotation.y = _player.yaw_toward(toward)
	_player.spring_arm_pivot.rotation.y = _player.armature.rotation.y
	_player.reset_physics_interpolation()
	_player.settle_camera()
	_put_out(0.0)
	_shelf.queue_free()
	_player.moves.wake()
	_smoke()
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_callback(_stand_up).set_delay(LIES_FOR)


func _stand_up() -> void:
	_over = true
	_player.exit_dialogue()
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_callback(_let_boss_go).set_delay(BOSS_WAITS)


func _on_died() -> void:
	_over = true
	_player.is_talking = false
	_let_boss_go()
	if is_instance_valid(_item):
		_item.global_position = _lava.safe_spot(_fell_at, null) + Vector3.UP * 0.5
	var calm := _pose.create_tween()
	calm.tween_property(_pose, ^"influence", 0.0, 0.25)
	calm.tween_callback(_pose.queue_free)
	create_tween().tween_callback(_put_out.bind(0.3)).set_delay(_player.death_pop_delay)
	_player.respawned.connect(queue_free, CONNECT_ONE_SHOT)


func _find_boss() -> Boss:
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var boss := node as Boss
		if boss != null and boss.arena != null and boss.is_fighting() and boss.holds_player() and boss.state_machine.current_state.name != &"Idle":
			return boss
	return null


func _is_fight_on() -> bool:
	return is_instance_valid(_boss) and _boss.is_alive()


func _hold_boss() -> void:
	if not _is_fight_on():
		return
	_boss._outside_time = 0.0
	if _held or _over:
		return
	var state := _boss.state_machine.current_state.name
	if state not in WAITS_IN or (state != &"Chase" and not _dark):
		return
	if state != &"Chase":
		_boss.state_machine.change_state(&"Chase")
	_held = true
	_boss.velocity = Vector3.ZERO
	_boss.play_anim(&"idle", 0.25)
	_boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func _let_boss_go() -> void:
	if not _held:
		return
	_held = false
	if is_instance_valid(_boss):
		_boss.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
		if _boss.state_machine.current_state.name == &"Chase":
			_boss.state_machine.current_state.enter(null)


func _build_shelf() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 0.2, 3.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	_shelf.add_child(shape)
	_shelf.add_to_group(&"camera_ignore")
	add_child(_shelf)
	_shelf.global_position = Vector3(_fell_at.x, _level - 0.22, _fell_at.z)


func _light_up() -> void:
	var skeleton := _player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	for flame in FLAMES:
		var holder := BoneAttachment3D.new()
		skeleton.add_child(holder)
		holder.bone_name = flame[0]
		var fire := _licks()
		holder.add_child(fire)
		fire.scale = Vector3.ONE * 0.05
		create_tween().tween_property(fire, ^"scale", Vector3.ONE * float(flame[1]), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fires.append(holder)
	_light.light_color = FIRE_COLOR
	_light.omni_range = 5.0
	add_child(_light)


func _licks() -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(1.7, 3.0, 1.7)
	var licks := MultiMeshInstance3D.new()
	licks.name = &"Flame"
	licks.multimesh = MultiMesh.new()
	licks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	licks.multimesh.mesh = box
	licks.multimesh.instance_count = LICKS
	for i in LICKS:
		var side := Vector3(0.2, 0.0, 0.0).rotated(Vector3.UP, TAU * i / LICKS)
		licks.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.45, 0.85)), side + Vector3.UP * randf_range(-0.1, 0.25)))
	licks.material_override = FLAME
	licks.custom_aabb = AABB(Vector3.ONE * -2.5, Vector3.ONE * 5.0)
	licks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return licks


func _put_out(seconds: float) -> void:
	_light.hide()
	if _fire_audio != null:
		_fire_audio.stop()
	if is_instance_valid(_pose) and not _over:
		_pose.queue_free()
	for holder in _fires:
		if not is_instance_valid(holder):
			continue
		if seconds <= 0.0:
			holder.queue_free()
			continue
		var fade := holder.create_tween()
		fade.tween_property(holder.get_child(0), ^"scale", Vector3.ONE * 0.05, seconds)
		fade.tween_callback(holder.queue_free)
	_fires.clear()


func _splash() -> void:
	var motion := _motion(3.0, 5.6, 34.0, Vector3(0.0, -9.8, 0.0))
	var glob := SphereMesh.new()
	glob.radius = 0.075
	glob.height = 0.15
	glob.radial_segments = 24
	glob.rings = 18
	glob.material = MOLTEN
	motion.particle_flag_align_y = true
	motion.scale_curve = _shrink()
	motion.scale_min = 0.3
	motion.scale_max = 1.5
	_burst(motion, glob, 13, 1.2, self)
	create_tween().tween_method(_spread_ring, 0.0, 1.0, RING_TIME)
	_burst(_motion(1.5, 5.0, 55.0, Vector3(0.0, 0.6, 0.0)), EMBER, 90, 2.0, self)


func _spread_ring(done: float) -> void:
	_surface.set_instance_shader_parameter(&"splash", Vector4(_fell_at.x, _fell_at.z, sqrt(done), 1.0 - done * done))


func _smoke() -> void:
	var motion := _motion(0.25, 0.7, 25.0, Vector3(0.0, 0.5, 0.0))
	motion.color = Color.WHITE
	motion.scale_min = 0.25
	motion.scale_max = 0.6
	motion.color_ramp = _ramp([Color(0.2, 0.17, 0.17, 0.0), Color(0.2, 0.17, 0.17, 0.5), Color(0.3, 0.27, 0.27, 0.0)])
	var smoke := _burst(motion, SMOKE, 16, 1.8, _player)
	smoke.explosiveness = 0.0
	smoke.position = Vector3.UP * 0.5


func _shrink() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.6, 0.8))
	curve.add_point(Vector2(1.0, 0.0))
	var shrink := CurveTexture.new()
	shrink.curve = curve
	return shrink


func _motion(slowest: float, fastest: float, spread: float, pull: Vector3) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.35
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = slowest
	motion.initial_velocity_max = fastest
	motion.gravity = pull
	motion.scale_min = 0.5
	motion.scale_max = 1.5
	motion.color = Color(1.0, 0.6, 0.2)
	return motion


func _ramp(colors: Array[Color]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray(colors)
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	return ramp


func _burst(motion: ParticleProcessMaterial, mesh: Mesh, amount: int, lifetime: float, parent: Node3D) -> GPUParticles3D:
	var burst := GPUParticles3D.new()
	burst.process_material = motion
	burst.draw_pass_1 = mesh
	burst.amount = amount
	burst.lifetime = lifetime
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.visibility_aabb = AABB(Vector3(-6.0, -3.0, -6.0), Vector3(12.0, 10.0, 12.0))
	burst.finished.connect(burst.queue_free)
	parent.add_child(burst)
	return burst


func _say(sound: AudioStream, volume: float, pitch: float) -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = sound
	speaker.bus = &"SFX"
	speaker.volume_db = volume
	speaker.pitch_scale = pitch
	add_child(speaker)
	speaker.play()
	return speaker
