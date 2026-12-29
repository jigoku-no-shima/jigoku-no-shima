extends Node3D

const SHAFT := preload("res://ui/ending/light_shaft.gdshader")
const MUSIC := preload("res://assets/music/start.mp3")
const Spot := preload("res://systems/audio/spot_sound.gd")
const GLOW_SOUND := preload("res://assets/sfx/world/halo_glow.wav")
const LAND_SOUND := preload("res://assets/sfx/world/halo_land.wav")
const BIOME_MUSIC := &"biome_music"
const HALO := &"halo"

const PLAYER_SHOT_AT := 5.8
const CRANE_AT := 11.4
const CRANE_SECONDS := 15.5
const TITLE_AT := 24.0
const DIM_AT := 0.2
const DIM_SECONDS := 2.2
const RAISE_AT := 0.7
const RAISE_SECONDS := 1.3
const KINDLE_AT := 1.7
const KINDLE_SECONDS := 0.9
const LEAVE_AT := 3.5
const ARRIVE_AT := 6.6
const SINK_AT := 7.0
const SETTLE_AT := 9.0
const LOWER_AT := 5.0
const SHAFT_AT := 4.6
const DAWN_AT := 8.6
const DAWN_SECONDS := 5.6
const LOOK_AT := 2.4

const CREW_RANGE := 45.0
const HAND := Vector3(0.14, 1.17, 0.34)
const HOVER := 0.85
const SIDE_LENS := 42.0
const FACE_LENS := 50.0
const FACE_REACH := 2.1
const FACE_GAP := 0.9
const FAR_LENS := 60.0
const SWEEP := 7.0
const VILLAGER_GAP := 1.5
const OPEN_GAP := 0.88
const OFF_LINE := 24.0
const NEAR_START := 4.4
const ISLAND := Vector3(250.0, 6.0, 262.0)
const FAR_DISTANCE := 500.0
const FAR_YAW := -33.0
const FAR_RISE := 23.0
const FAR_TILT := 10.5

const DIM_ENERGY := 0.5
const DIM_SUN := 0.4
const DIM_TOP := Color(0.1, 0.14, 0.27)
const DIM_LOW := Color(0.36, 0.36, 0.46)
const DAWN_FILL := {
	&"fill_top": Color(0.15, 0.27, 0.56),
	&"fill_low": Color(1.0, 0.72, 0.46),
	&"fill_ground": Color(0.62, 0.5, 0.62),
}
const DAWN_CLOCK := 612.0 / 720.0
const WARM := Color(1.0, 0.8, 0.48)
const DAWN_LIGHT := Color(1.0, 0.82, 0.58)
const DAWN_ENERGY := 1.6

var _player: Player
var _kazuo: NPC
var _day_night: Node3D
var _world: WorldEnvironment
var _rest_environment: Environment
var _environment: Environment
var _sky: ShaderMaterial
var _rest_clock := 0.0
var _rest_energy := 1.0
var _rest_sun := 1.0
var _sea: MeshInstance3D
var _rest_sea: ShaderMaterial
var _modes: Dictionary[Node, ProcessMode] = {}
var _yaws: Dictionary[NPC, Vector2] = {}
var _camera: Camera3D
var _halo: Node3D
var _halo_parts: Array[MeshInstance3D] = []
var _ring := Vector3.ZERO
var _face := Vector3.UP
var _arm: ArmRaise
var _glow: OmniLight3D
var _flare: MeshInstance3D
var _shaft: MeshInstance3D
var _spot: SpotLight3D
var _key: DirectionalLight3D
var _sun: DirectionalLight3D
var _motes: GPUParticles3D
var _burst: GPUParticles3D
var _head := Vector3.ZERO
var _middle := Vector3.ZERO
var _side_view := Vector2.ZERO
var _face_view := Vector2.ZERO
var _crane_view := Vector2.ZERO
var _side_reach := 3.0
var _kindled := false
var _settled := false
var _worn := false


class ArmRaise:
	extends SkeletonModifier3D

	var amount := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		_point(&"upperarm.l", 0.0)
		_point(&"lowerarm.l", 20.0)

	func _point(bone_name: StringName, bend: float) -> void:
		var skeleton := get_skeleton()
		var bone := skeleton.find_bone(bone_name)
		if bone == -1:
			return
		var turn := deg_to_rad(lerpf(-85.0, 48.0, amount) + bend)
		var pose := skeleton.get_bone_global_pose(bone)
		var swing := Quaternion(pose.basis.y.normalized(), Vector3(0.14, sin(turn), cos(turn)).normalized())
		pose.basis = Basis(Quaternion.IDENTITY.slerp(swing, smoothstep(0.0, 0.3, amount))) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


func begin(player: Player, kazuo: NPC) -> void:
	_player = player
	_kazuo = kazuo
	_player.armature.rotation.y = _player.yaw_toward(_kazuo.global_position)
	_kazuo.rotation.y = _yaw_between(_kazuo.global_position, _player.global_position)
	_head = _player.equipment.head.global_position
	_middle = (_player.global_position + _kazuo.global_position) * 0.5 + Vector3.UP * 0.92
	_wake_scene()
	_take_sky()
	_make_halo()
	_make_lights()
	_make_particles()
	_plan_shots()
	_camera = Camera3D.new()
	_camera.far = _player.camera.far
	add_child(_camera)
	_camera.current = true
	_music(true)


func show_at(time: float) -> void:
	_show_people(time)
	_show_halo(time)
	_show_camera(time)
	_show_sky(time)
	if time >= KINDLE_AT and not _kindled:
		_kindled = true
		Spot.play_at(self, GLOW_SOUND, _head)
	if time >= SETTLE_AT and not _settled:
		_settle()


func finish() -> void:
	for node in _modes:
		if is_instance_valid(node):
			node.process_mode = _modes[node]
	for npc in _yaws:
		if is_instance_valid(npc):
			npc.rotation.y = _yaws[npc].x
	if _arm != null:
		_arm.free()
	if _world != null:
		_world.environment = _rest_environment
		_day_night.sky_anchor.show()
		_day_night.phase = 0
		_day_night.set_day()
		_day_night.timer.start()
	if _sea != null:
		_sea.material_override = _rest_sea
	_player.camera.current = true
	_music(false)


func _music(on: bool) -> void:
	var music := get_tree().get_first_node_in_group(BIOME_MUSIC)
	if music == null:
		return
	if on:
		music.play_override(MUSIC)
	else:
		music.clear_override()


func _yaw_between(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


func _wake(node: Node) -> void:
	_modes[node] = node.process_mode
	node.process_mode = PROCESS_MODE_ALWAYS


func _wake_scene() -> void:
	_wake(_player.anim_tree)
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc == null or npc.global_position.distance_to(_player.global_position) > CREW_RANGE:
			continue
		if npc.bubble != null:
			npc.bubble.hide_now()
		for mixer in npc.find_children("*", "AnimationMixer", true, false):
			_wake(mixer)
		if npc != _kazuo:
			_yaws[npc] = Vector2(npc.rotation.y, _yaw_between(npc.global_position, _player.global_position))
	var map := _player.get_parent()
	for particles in map.find_children("*", "GPUParticles3D", true, false):
		_wake(particles)
	var terrain := map.get_node_or_null(^"Terrain3D")
	if terrain != null:
		_wake(terrain)
	_sea = map.get_node_or_null(^"Sea/Near") as MeshInstance3D
	if _sea != null:
		_rest_sea = _sea.material_override as ShaderMaterial
		_sea.material_override = _rest_sea.duplicate()
	var skeleton := _kazuo.get_node_or_null(^"Model/Armature/Skeleton3D") as Skeleton3D
	if skeleton != null:
		_wake(skeleton)
		_arm = ArmRaise.new()
		skeleton.add_child(_arm)


func _take_sky() -> void:
	_day_night = _player.get_node_or_null(^"../DayNight") as Node3D
	if _day_night == null:
		return
	_day_night.sky_anchor.hide()
	_rest_sun = _day_night.sun_light.light_energy
	_world = _day_night.get_node(^"WorldEnvironment") as WorldEnvironment
	_rest_environment = _world.environment
	_environment = _rest_environment.duplicate()
	_environment.sky = _rest_environment.sky.duplicate()
	_sky = _rest_environment.sky.sky_material.duplicate()
	_environment.sky.sky_material = _sky
	_rest_clock = _day_night.clock()
	_rest_energy = _environment.background_energy_multiplier
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_depth_begin = 620.0
	_environment.fog_depth_end = 2700.0
	_environment.fog_depth_curve = 0.8
	_environment.fog_density = 1.0
	_environment.fog_aerial_perspective = 1.0
	_environment.fog_sky_affect = 0.0
	_world.environment = _environment


func _make_halo() -> void:
	_halo = Items.get_item(HALO).model.instantiate() as Node3D
	add_child(_halo)
	var box := AABB()
	for mesh: MeshInstance3D in _halo.find_children("*", "MeshInstance3D", true, false):
		_halo_parts.append(mesh)
		var part := _halo.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		if box.size == Vector3.ZERO:
			var thin := Vector3.ZERO
			thin[mesh.get_aabb().get_shortest_axis_index()] = 1.0
			_face = (_halo.global_basis.inverse() * mesh.global_basis * thin).normalized()
			box = part
		box = box.merge(part)
	_ring = box.get_center()


func _make_lights() -> void:
	_glow = OmniLight3D.new()
	_glow.light_color = WARM
	_glow.omni_range = 4.0
	add_child(_glow)
	_flare = _make_quad(Vector2.ONE, _soft_look())
	_shaft = _make_quad(Vector2(2.6, 46.0), ShaderMaterial.new())
	_shaft.material_override.shader = SHAFT
	_shaft.global_position = _player.global_position + Vector3.UP * 23.0
	_spot = SpotLight3D.new()
	_spot.light_color = WARM
	_spot.spot_range = 12.0
	_spot.spot_angle = 11.0
	_spot.spot_angle_attenuation = 1.6
	_spot.rotation_degrees.x = -90.0
	_spot.shadow_enabled = true
	add_child(_spot)
	_spot.global_position = _player.global_position + Vector3.UP * 8.0
	_key = DirectionalLight3D.new()
	_key.light_color = DAWN_LIGHT
	_key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_key.shadow_enabled = true
	add_child(_key)
	_key.global_basis = Basis.looking_at(Vector3(-1.0, -0.62, -0.75))
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.86, 0.6)
	_sun.light_angular_distance = 1.5
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	add_child(_sun)
	_sun.global_basis = Basis.from_euler(Vector3(deg_to_rad(-6.5), deg_to_rad(FAR_YAW - 33.0) + PI, 0.0))


func _make_quad(size: Vector2, look: Material) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = size
	quad.material_override = look
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 40.0
	add_child(quad)
	return quad


func _soft_look() -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.albedo_texture = GroundBurst._soft_dot()
	look.disable_fog = true
	return look


func _make_particles() -> void:
	_motes = _make_motes(70, 4.5, 0.8, 2.6)
	_motes.global_position = _player.global_position + Vector3.UP * 1.5
	_motes.process_material.gravity = Vector3(0.0, -0.06, 0.0)
	_motes.process_material.initial_velocity_max = 0.12
	_burst = _make_motes(60, 2.4, 0.34, 0.05)
	_burst.process_material.emission_ring_inner_radius = 0.26
	_burst.global_position = _head + _ring
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.process_material.initial_velocity_min = 0.35
	_burst.process_material.initial_velocity_max = 1.3
	_burst.process_material.damping_min = 0.4
	_burst.process_material.damping_max = 0.8
	_burst.process_material.gravity = Vector3(0.0, 0.12, 0.0)


func _make_motes(amount: int, lifetime: float, reach: float, height: float) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_radius = reach
	motion.emission_ring_inner_radius = 0.0
	motion.emission_ring_height = height
	motion.spread = 180.0
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.25
	motion.turbulence_influence_max = 0.08
	motion.scale_min = 0.4
	motion.scale_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(WARM, 0.0), Color(1.0, 0.86, 0.55), WARM, Color(WARM, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var look := _soft_look()
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(1.2, 1.2, 1.2)
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.024
	dot.material = look
	var motes := GPUParticles3D.new()
	motes.process_material = motion
	motes.draw_pass_1 = dot
	motes.amount = amount
	motes.lifetime = lifetime
	motes.emitting = false
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_aabb = AABB(Vector3(-6.0, -6.0, -6.0), Vector3(12.0, 14.0, 12.0))
	add_child(motes)
	return motes


func _plan_shots() -> void:
	var line := rad_to_deg(_yaw_between(_player.global_position, _kazuo.global_position))
	var top := _head + Vector3.UP * (HOVER + _ring.y)
	_side_reach = maxf(3.0, _player.global_position.distance_to(_kazuo.global_position) * 1.5)
	_side_view = _find_view(_middle, _side_reach, line, [110.0, -110.0, 95.0, -95.0, 125.0, -125.0, 78.0, -78.0, 142.0, -142.0, 60.0, -60.0], [5.0, 15.0, 30.0, 48.0, 65.0],
		[_head + Vector3.UP * 0.1, _player.global_position + Vector3.UP * 0.35, _kazuo.to_global(HAND), _kazuo.global_position + Vector3.UP * 0.35], [_player, _kazuo], [_side_reach * OPEN_GAP, 2.1, VILLAGER_GAP])
	var side := signf(wrapf(_side_view.x - line, -180.0, 180.0))
	_face_view = _find_view(_head, FACE_REACH, line, [34.0 * side, -41.0 * side, 46.0 * side, -53.0 * side, 60.0 * side, -67.0 * side, 78.0 * side, -85.0 * side, 105.0 * side, -112.0 * side, 180.0], [-3.0, 6.0, 18.0, 35.0, 60.0],
		[_head + Vector3.UP * 0.15, _player.global_position + Vector3.UP * 0.4, top], [_player], [FACE_GAP])
	_crane_view = _find_crane(line)


func _find_view(focus: Vector3, reach: float, line: float, turns: Array[float], rises: Array[float], targets: Array[Vector3], ignored: Array[CollisionObject3D], gaps: Array[float]) -> Vector2:
	for rise in rises:
		for gap in gaps:
			for turn in turns:
				var view := Vector2(line + turn, rise)
				if [0.0, SWEEP * 0.5, SWEEP].all(func(turned: float) -> bool: return _sees(_orbit(focus, view + Vector2(turned, 0.0), reach, 0.0).origin, targets, ignored, gap)):
					return view
	return Vector2(line + turns[0], rises[-1])


func _find_crane(line: float) -> Vector2:
	var focus := _player.global_position + Vector3.UP * 0.7
	for lift: float in [36.0, 50.0, 64.0]:
		for turn: float in [0.0, 18.0, -18.0, 36.0, -36.0, 58.0, -58.0, 85.0, -85.0, 120.0, -120.0, 160.0]:
			var view := Vector2(FAR_YAW + turn, lift)
			if absf(wrapf(view.x + 180.0 - line, -180.0, 180.0)) > OFF_LINE and _crane_clear(view, focus):
				return view
	return Vector2(FAR_YAW, 64.0)


func _crane_clear(view: Vector2, focus: Vector3) -> bool:
	for step in 34:
		var spot := _crane_pose(step / 60.0, view).origin
		if spot.distance_to(focus) < 40.0 and not _sees(spot, [focus], [_player]):
			return false
	return true


func _sees(from: Vector3, targets: Array[Vector3], ignored: Array[CollisionObject3D], gap: float = VILLAGER_GAP) -> bool:
	var space := get_world_3d().direct_space_state
	var rids: Array[RID] = []
	for body in ignored:
		rids.append(body.get_rid())
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.35
	ball.transform.origin = from
	if not space.intersect_shape(ball, 1).is_empty():
		return false
	for npc in get_tree().get_nodes_in_group(NPC.GROUP):
		if npc not in ignored and npc.global_position.distance_to(from) < gap:
			return false
	for target in targets:
		var ray := PhysicsRayQueryParameters3D.create(target, from, 0xFFFFFFFF, rids)
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


func _orbit(focus: Vector3, view: Vector2, reach: float, tilt: float) -> Transform3D:
	var yaw := deg_to_rad(view.x)
	var rise := deg_to_rad(view.y)
	var out := Basis.from_euler(Vector3(-rise, yaw, 0.0)).z
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt) - rise, yaw, 0.0)), focus + out * reach)


func _crane_pose(along: float, view: Vector2) -> Transform3D:
	var reach := NEAR_START * pow(FAR_DISTANCE / NEAR_START, along)
	var focus := (_player.global_position + Vector3.UP * 0.7).lerp(ISLAND, (reach - NEAR_START) / (FAR_DISTANCE - NEAR_START))
	var rise := lerpf(lerpf(9.0, view.y, smoothstep(0.02, 0.34, along)), FAR_RISE, smoothstep(0.5, 1.0, along))
	var yaw := rad_to_deg(lerp_angle(deg_to_rad(view.x), deg_to_rad(FAR_YAW), smoothstep(0.15, 0.95, along)))
	return _orbit(focus, Vector2(yaw, rise), reach, FAR_TILT * smoothstep(0.45, 1.0, along))


func _show_camera(time: float) -> void:
	if time < PLAYER_SHOT_AT:
		var focus := _middle
		focus.y = lerpf(_middle.y, _head.y + 0.7, _ramp(time, LEAVE_AT - 0.8, PLAYER_SHOT_AT))
		_camera.fov = SIDE_LENS
		_camera.global_transform = _orbit(focus, _side_view + Vector2(SWEEP * time / PLAYER_SHOT_AT, 0.0), _side_reach * (1.0 - 0.018 * time), 0.0)
	elif time < CRANE_AT:
		var down := smoothstep(SINK_AT - 0.6, SETTLE_AT + 0.4, time)
		var close := smoothstep(PLAYER_SHOT_AT, CRANE_AT, time)
		_camera.fov = FACE_LENS
		_camera.global_transform = _orbit(_head + Vector3.UP * lerpf(0.72, 0.12, down), _face_view + Vector2(SWEEP * close, 0.0), lerpf(FACE_REACH, 1.65, close), 0.0)
	else:
		var along := _smoother((time - CRANE_AT) / CRANE_SECONDS)
		var drift := 7.0 * (1.0 - exp(minf(CRANE_AT + CRANE_SECONDS - 2.0 - time, 0.0) / 60.0))
		_camera.fov = lerpf(50.0, FAR_LENS, along)
		_camera.global_transform = _crane_pose(along, _crane_view)
		_camera.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(drift)), Vector3.ZERO) * _camera.global_transform.translated(-ISLAND)
		_camera.global_position += ISLAND
	_key.directional_shadow_max_distance = clampf(_camera.global_position.distance_to(_head) * 2.4, 60.0, 1100.0)


func _smoother(amount: float) -> float:
	var x := clampf(amount, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func _ramp(time: float, from: float, to: float) -> float:
	return smoothstep(from, to, time)


func _show_people(time: float) -> void:
	if _arm != null:
		_arm.amount = _ramp(time, RAISE_AT, RAISE_AT + RAISE_SECONDS) * (1.0 - _ramp(time, LOWER_AT, LOWER_AT + 1.4))
	var delay := 0.0
	for npc in _yaws:
		npc.rotation.y = lerp_angle(_yaws[npc].x, _yaws[npc].y, _ramp(time, LOOK_AT + delay, LOOK_AT + delay + 1.1))
		delay += 0.35


func _show_halo(time: float) -> void:
	var seat := _player.equipment.head.global_transform
	var shown := Vector3(sin(deg_to_rad(_side_view.x + 25.0)), 0.25, cos(deg_to_rad(_side_view.x + 25.0))).normalized()
	var turned := Basis(Quaternion(_face, shown))
	var hand := Transform3D(turned, _kazuo.to_global(HAND) - turned * _ring)
	var hover := seat.translated(Vector3.UP * HOVER)
	var fly := _ramp(time, LEAVE_AT, ARRIVE_AT)
	var sink := _ramp(time, SINK_AT, SETTLE_AT)
	var at := hand.interpolate_with(hover, fly)
	at.origin.y += sin(PI * fly) * 0.12
	at = at.interpolate_with(seat, sink)
	var size := maxf(_ramp(time, KINDLE_AT, KINDLE_AT + KINDLE_SECONDS), 0.001)
	_halo.visible = time > KINDLE_AT and not _worn
	for mesh in _halo_parts:
		mesh.transparency = 1.0 - size
	_halo.global_transform = at.translated_local(_ring).scaled_local(Vector3.ONE * size).translated_local(-_ring)
	var center := _halo.to_global(_ring)
	var pulse := exp(-absf(time - SETTLE_AT) * (9.0 if time < SETTLE_AT else 2.2))
	var gone := 1.0 - _ramp(time, CRANE_AT, CRANE_AT + 3.0)
	_glow.global_position = center
	_glow.light_energy = (0.8 * size + 1.8 * pulse) * gone
	_flare.global_position = center
	_flare.scale = Vector3.ONE * (0.6 + 2.0 * pulse)
	_flare.material_override.albedo_color = Color(WARM * (0.45 * pulse), 1.0)
	var beam := _ramp(time, SHAFT_AT, SHAFT_AT + 2.6)
	_shaft.material_override.set_shader_parameter(&"strength", (0.55 * beam + 0.25 * pulse) * (1.0 - _ramp(time, CRANE_AT + 5.0, CRANE_AT + 11.0)))
	_spot.light_energy = (7.0 * beam + 5.0 * pulse) * gone
	_motes.emitting = time > SHAFT_AT and time < CRANE_AT + 1.0


func _show_sky(time: float) -> void:
	var dawn := _ramp(time, DAWN_AT, DAWN_AT + DAWN_SECONDS)
	var dim := _ramp(time, DIM_AT, DIM_AT + DIM_SECONDS)
	_key.light_energy = DAWN_ENERGY * dawn
	_sun.light_energy = dawn
	_key.visible = dawn > 0.0
	_sun.visible = dawn > 0.0
	if _sea != null:
		var out := _ramp(time, CRANE_AT + 5.0, CRANE_AT + 11.0)
		_sea.material_override.set_shader_parameter(&"whitecaps", lerpf(_rest_sea.get_shader_parameter(&"whitecaps"), 0.05, out))
		_sea.material_override.set_shader_parameter(&"wave_height", lerpf(_rest_sea.get_shader_parameter(&"wave_height"), 0.3, out))
	if _environment == null:
		return
	var energy := lerpf(lerpf(_rest_energy, DIM_ENERGY, dim), 1.0, dawn)
	_environment.background_energy_multiplier = energy
	_environment.ambient_light_energy = energy
	_day_night.sun_light.light_energy = lerpf(_rest_sun, DIM_SUN, dim) * (1.0 - dawn)
	if dim < 1.0:
		_day_night.paint(_sky, _rest_clock, energy)
	else:
		_day_night.paint(_sky, DAWN_CLOCK, energy)
		_sky.set_shader_parameter(&"sun_way", _sun.global_basis.z)
		for part: StringName in DAWN_FILL:
			_sky.set_shader_parameter(part, _day_night.linear(DAWN_FILL[part]))
	var veil := dim * (1.0 - dawn)
	var top: Vector3 = _day_night.linear(DIM_TOP)
	var low: Vector3 = _day_night.linear(DIM_LOW)
	_sky.set_shader_parameter(&"mood_top", Vector4(top.x, top.y, top.z, veil))
	_sky.set_shader_parameter(&"mood_low", Vector4(low.x, low.y, low.z, veil))


func _settle() -> void:
	_settled = true
	Spot.play_at(self, LAND_SOUND, _head)
	_burst.restart()
	for index in Inventory.capacity():
		if Inventory.slot(index).get("id") == HALO:
			Inventory.mark_equipped(index)
			break
	var halo := Items.get_item(HALO) as EquipmentData
	if Inventory.count(HALO) > 0 and not _player.equipment.is_equipped(halo):
		_player.equip(HALO)
	_worn = _player.equipment.is_equipped(halo)
	_halo.visible = not _worn
