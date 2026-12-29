extends Node3D

signal broke
signal freed

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Look := preload("res://characters/enemies/onibi/onibi_look.gd")
const Ribbon := preload("res://assets/cave/spirit_ribbon.gd")
const SEAL := preload("res://assets/cave/spirit_seal.gdshader")
const FIRE := preload("res://assets/cave/cage_fire.gdshader")
const WAVE := preload("res://assets/cave/spirit_wave.gdshader")
const Spot := preload("res://systems/audio/spot_sound.gd")
const SEAL_SOUND := preload("res://assets/sfx/spirit/seal.wav")
const LOCK_SOUND := preload("res://assets/sfx/spirit/lock.wav")
const LEAVE_SOUND := preload("res://assets/sfx/spirit/leave.wav")
const BURST_SOUND := preload("res://assets/sfx/spirit/burst.wav")
const LAST_SOUND := preload("res://assets/sfx/spirit/last.wav")
const SPARK := Color(0.55, 0.9, 1.0)
const SPARK_END := Color(0.2, 0.45, 0.9, 0.0)
const IRON := Color(0.12, 0.12, 0.14)
const RUST := Color(0.6, 0.32, 0.17)
const DUST_TINT := Color(0.3, 0.5, 0.75)
const SEAL_SIZE := 1.35
const DRAW_SECONDS := 0.35
const BURN_SECONDS := 0.45
const BREATH_SECONDS := 0.15
const DROP_SECONDS := 0.8
const LEAVE_SECONDS := 0.6
const TURN_SECONDS := 0.55
const CIRCLE_SECONDS := 1.9
const CLIMB_SECONDS := 1.15
const FLIGHT_SECONDS := LEAVE_SECONDS + TURN_SECONDS + CIRCLE_SECONDS + CLIMB_SECONDS
const WASH_SECONDS := 0.85
const WAVE_SECONDS := 1.6
const MOTE_SECONDS := 4.0
const REST_SCALE := 0.77
const RADIUS := 1.15
const CLIMB_TURNS := 1.5
const CAGE_HALF := Vector2(1.52, 1.02)
const OVER_CAGE := 2.75
const OVER_DOOR := 2.25
const DOOR_SPOT := Vector2(0.6, 1.4)
const MAX_CEILING := 9.0
const BAR_FLAME := Vector2(0.17, 1.1)
const BAR_FLAMES := 22
const SMALL_HALF := Vector2(0.75, 0.8)
const OVER_SMALL := 2.1
const FOLLOW := 11.0

var cage: CollisionObject3D
var spirit: CollisionObject3D
var player: Player
var lock_spot := Vector3.ZERO
var exit_spot := Vector3.ZERO
var last := false
var hangs := false
var wood := IRON

var _soul := Node3D.new()
var _look: Look
var _light: OmniLight3D
var _ribbon: Ribbon
var _fire := ShaderMaterial.new()
var _flames: ShaderMaterial
var _start := Vector3.ZERO
var _center := Vector3.ZERO
var _ceiling := 5.0
var _radius := RADIUS
var _upward := false
var _side := -1.0
var _in_front := true
var _camera: Camera3D
var _might := 1.0
var _half := CAGE_HALF
var _over := OVER_CAGE
var _drift := Vector3.ZERO

func _ready() -> void:
	_might = 1.5 if last else 1.0
	_upward = exit_spot.y > OVER_CAGE
	spirit.get_node(^"FlameSway").free()
	var model := spirit.get_node(^"Model") as Node3D
	add_child(_soul)
	_soul.global_transform = model.global_transform
	model.reparent(_soul)
	_light = spirit.get_node(^"Light")
	_light.reparent(_soul)
	_start = _soul.position
	_center = _player_spot()
	if hangs:
		_half = SMALL_HALF
		_over = OVER_SMALL
		_set_out_from_wreck()
		return
	_light_bars()
	var seal := _draw_seal()
	Spot.play_at(self, SEAL_SOUND, to_global(lock_spot))
	var tween := create_tween()
	tween.tween_method(_set_shader.bind(seal, &"drawn"), 0.0, 1.0, DRAW_SECONDS)
	tween.parallel().tween_method(_set_shader.bind(_fire, &"power"), 0.0, 1.0, DRAW_SECONDS)
	tween.tween_callback(_kindle)
	tween.tween_method(_set_shader.bind(seal, &"burnt"), 0.0, 1.0, BURN_SECONDS)
	tween.parallel().tween_method(_set_shader.bind(_fire, &"reach"), 0.4, 4.0, BURN_SECONDS)
	tween.parallel().tween_method(_set_shader.bind(_flames, &"strength"), 0.0, 1.0, BURN_SECONDS)
	tween.parallel().tween_method(_swell, 0.0, 1.0, BURN_SECONDS)
	tween.tween_callback(_break_lock)
	tween.tween_interval(BREATH_SECONDS)
	_let_go(tween)

func _set_out_from_wreck() -> void:
	var at := to_global(lock_spot)
	_kindle()
	_throw_iron(at)
	_throw_iron(at).material_override = GroundBurst.Debris.look(wood)
	Sparks.burst(self, at, 30, 0.8, SPARK, SPARK_END, Vector3.ONE * 0.3, 1.5, 4.0, Vector3(0.0, -3.0, 0.0))
	for side: Vector3 in [Vector3(0.0, 0.1, 0.6), Vector3(0.6, 0.1, -0.3), Vector3(-0.6, 0.1, -0.3)]:
		_raise_dust(side)
	_shake(0.06, 0.45)
	var tween := create_tween()
	tween.tween_method(_swell, 0.0, 1.0, DROP_SECONDS)
	tween.tween_callback(func() -> void: _look.windup = 0.0)
	_let_go(tween)

func _let_go(tween: Tween) -> void:
	tween.tween_callback(_set_out)
	tween.tween_method(_fly, 0.0, FLIGHT_SECONDS, FLIGHT_SECONDS)
	tween.tween_callback(_burst)
	tween.tween_interval(WASH_SECONDS)
	tween.tween_callback(freed.emit)
	tween.tween_interval(MOTE_SECONDS)
	tween.tween_callback(queue_free)

func _set_shader(value: Variant, look: ShaderMaterial, property: StringName) -> void:
	look.set_shader_parameter(property, value)

func _light_bars() -> void:
	_fire.shader = FIRE
	_fire.set_shader_parameter(&"source", to_global(lock_spot))
	_fire.set_shader_parameter(&"reach", 0.4)
	_fire.set_shader_parameter(&"glowing", 0.4)
	_cover_cage(_fire)
	_flames = Fx.flame_material(BAR_FLAME.x, 0.0, BAR_FLAME.y)
	_flames.set_shader_parameter(&"push", 0.0)
	_flames.set_shader_parameter(&"round_foot", 0.3)
	_flames.set_shader_parameter(&"halo", 0.0)
	_flames.set_shader_parameter(&"strength", 0.0)
	var spots: Array[Transform3D] = []
	for i in BAR_FLAMES:
		var turn := TAU * i / BAR_FLAMES
		var edge := Vector2.from_angle(turn)
		edge *= minf(CAGE_HALF.x / maxf(absf(edge.x), 0.001), CAGE_HALF.y / maxf(absf(edge.y), 0.001))
		spots.append(Transform3D(Basis.from_scale(Vector3.ONE * randf_range(0.75, 1.25)), Vector3(edge.x, 0.05 if i % 2 == 0 else 1.0, edge.y)))
	var fires := Fx.cards(Fx.flame_box(BAR_FLAME.x, 0.0, BAR_FLAME.y), _flames, spots)
	add_child(fires)
	fires.global_transform = cage.global_transform
	broke.connect(func() -> void: fires.create_tween().tween_method(_set_shader.bind(_flames, &"strength"), 1.0, 0.0, 0.9).finished.connect(fires.queue_free))

func _cover_cage(look: Material) -> void:
	for part: MeshInstance3D in cage.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = look

func _draw_seal() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = SEAL
	look.set_shader_parameter(&"seed", randf() * 50.0)
	var seal := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SEAL_SIZE
	seal.mesh = quad
	seal.material_override = look
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seal.position = lock_spot
	add_child(seal)
	broke.connect(seal.queue_free)
	return look

func _kindle() -> void:
	(_soul.get_child(0) as Node3D).scale = Vector3.ONE * 1.3
	_soul.scale = Vector3.ONE * REST_SCALE
	_look = Look.new()
	_look.model = _soul.get_child(0)
	_soul.add_child(_look)
	Fx.burst(self, _soul.global_position, 0.8, 0.35, 2.0)

func _swell(progress: float) -> void:
	_look.windup = progress * 0.7
	_soul.scale = Vector3.ONE * REST_SCALE * (1.0 + 0.2 * progress)
	var time := Time.get_ticks_msec() * 0.001
	_soul.position = _start + Vector3(sin(time * 13.0), sin(time * 9.0) * 0.6, cos(time * 11.0)) * 0.02 * progress
	_light.light_energy = 1.0 + 2.5 * progress
	_light.omni_range = 3.0 + 3.0 * progress

func _break_lock() -> void:
	broke.emit()
	_look.windup = 0.0
	var at := to_global(lock_spot)
	Spot.play_at(self, LOCK_SOUND, at)
	Fx.burst(self, at, 1.3, 0.45, 5.0)
	Sparks.burst(self, at, 40, 0.9, SPARK, SPARK_END, Vector3.ONE * 0.25, 2.5, 5.5, Vector3(0.0, -3.0, 0.0))
	_throw_iron(at)
	_raise_dust(Vector3(0.0, 2.2, 0.0) if _upward else Vector3(0.0, 0.1, 1.3))
	_send_wave(at, 5.0, 0.5, 0.45)
	_shake(0.05, 0.4)
	var tween := create_tween()
	tween.tween_method(_set_shader.bind(_fire, &"power"), 1.0, 0.0, 0.9)
	tween.tween_callback(_cover_cage.bind(null))

func _raise_dust(at: Vector3) -> void:
	var dust := GroundBurst.spawn(self, to_global(at), 0.8, 0.0, 0.8)
	var puffs := dust.get_child(0) as GPUParticles3D
	((puffs.draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = DUST_TINT

func _throw_iron(at: Vector3) -> GPUParticles3D:
	var bits := GPUParticles3D.new()
	bits.amount = 12
	bits.lifetime = 0.7
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.local_coords = false
	bits.visibility_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3(0.0, 0.8, 1.0)
	motion.spread = 55.0
	motion.initial_velocity_min = 2.0
	motion.initial_velocity_max = 4.5
	motion.gravity = Vector3(0.0, -12.0, 0.0)
	motion.scale_min = 0.5
	bits.process_material = motion
	bits.draw_pass_1 = GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.CHIP, Vector3(0.14, 0.08, 0.06))
	bits.material_override = GroundBurst.Debris.look(IRON)
	add_child(bits)
	bits.global_position = at
	return bits

func _set_out() -> void:
	_center = _player_spot()
	_in_front = _center.z > _half.y + 0.2
	_side = 1.0 if _center.x < -0.35 else -1.0
	var hit := _ray(_center + Vector3.UP * 1.5, _center + Vector3.UP * MAX_CEILING)
	_ceiling = hit.y if hit != Vector3.INF else 5.0
	_drift = Vector3.ZERO
	Spot.play_at(self, LEAVE_SOUND, to_global(_center) + Vector3.UP)
	_ribbon = Ribbon.new()
	add_child(_ribbon)

func _player_spot() -> Vector3:
	if not is_instance_valid(player):
		return _center if _center != Vector3.ZERO else Vector3(0.0, 0.0, 2.2)
	return to_local(player.global_position).limit_length(6.0)

func _ray(from: Vector3, to: Vector3) -> Vector3:
	var skip: Array[RID] = [cage.get_rid()]
	if is_instance_valid(player):
		skip.append(player.get_rid())
	var query := PhysicsRayQueryParameters3D.create(to_global(from), to_global(to), 1, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return Vector3.INF if hit.is_empty() else to_local(hit.position)

func _fly(time: float) -> void:
	var delta := get_process_delta_time()
	_center = _center.lerp(_player_spot(), 1.0 - exp(-6.0 * delta))
	var before := _soul.global_position
	var left := delta
	while left > 0.0:
		var step := minf(left, 0.008)
		_drift += ((_spot_at(time) - _soul.position) * FOLLOW * FOLLOW - _drift * 2.0 * FOLLOW) * step
		_soul.position += _drift * step
		left -= step
	var velocity := (_soul.global_position - before) / maxf(delta, 0.001)
	_look.velocity = velocity
	_ribbon.add_spot(_soul.global_position)
	_soul.scale = Vector3.ONE * lerpf(REST_SCALE * 1.2, 0.6, clampf(time / LEAVE_SECONDS, 0.0, 1.0))
	var to_player := _center - _soul.position
	if Vector2(to_player.x, to_player.z).length() > 0.3:
		_soul.rotation.y = lerp_angle(_soul.rotation.y, atan2(to_player.x, to_player.z), 1.0 - exp(-10.0 * delta))

func _spot_at(time: float) -> Vector3:
	if time < LEAVE_SECONDS:
		var out := time / LEAVE_SECONDS
		return _start.lerp(exit_spot, out * out * (2.0 - out))
	time -= LEAVE_SECONDS
	if time < TURN_SECONDS:
		var turn := time / TURN_SECONDS
		var to := _circle(0.0)
		var bend := Vector3(lerpf(exit_spot.x, to.x, 0.25), exit_spot.y, exit_spot.z + 0.15)
		if _upward:
			bend = exit_spot.lerp(to, 0.5) + Vector3.UP * 0.4
		elif not _in_front:
			bend = exit_spot + Vector3(0.0, 2.2, 0.8)
		var spot := exit_spot.lerp(bend, turn).lerp(bend.lerp(to, turn), turn)
		return spot if _in_front else _clear_cage(spot, turn)
	time -= TURN_SECONDS
	if time < CIRCLE_SECONDS:
		return _circle(time / CIRCLE_SECONDS)
	var climb := minf((time - CIRCLE_SECONDS) / CLIMB_SECONDS, 1.0)
	var from := _circle(1.0)
	var angle := _angle(1.0 + CLIMB_TURNS * climb * (0.4 + 0.6 * climb))
	var wide := _radius * lerpf(1.0, 0.2, climb)
	return Vector3(_center.x + sin(angle) * wide, lerpf(from.y, _ceiling - 0.25, climb * climb), _center.z + cos(angle) * wide)

func _angle(progress: float) -> float:
	var first := atan2(-_center.x, -_center.z) if _upward or not _in_front else _side * PI * 0.5
	return first - _side * TAU * progress * (1.0 if _in_front and not _upward else -1.0)

func _circle(progress: float) -> Vector3:
	var angle := _angle(progress)
	var tall := lerpf(1.1, 3.0, progress) if _in_front and not _upward else 2.9 - 1.5 * sin(progress * PI)
	var middle := _center + Vector3.UP * tall
	var way := Vector3(sin(angle), 0.0, cos(angle))
	var hit := _ray(middle, middle + way * (RADIUS + 0.35))
	var free := RADIUS if hit == Vector3.INF else maxf(hit.distance_to(middle) - 0.35, 0.5)
	_radius = lerpf(_radius, free, 0.25)
	var spot := middle + way * _radius
	return _clear_cage(spot, smoothstep(0.2, 0.4, progress) if _in_front and not _upward else 1.0)

func _clear_cage(spot: Vector3, amount: float) -> Vector3:
	var over := _over * (1.0 - smoothstep(0.3, 0.9, Vector2(maxf(absf(spot.x) - _half.x, 0.0), maxf(absf(spot.z) - _half.y, 0.0)).length()))
	if not _upward and not hangs:
		over = maxf(over, OVER_DOOR * (1.0 - smoothstep(0.5, 1.0, Vector2(spot.x, spot.z).distance_to(DOOR_SPOT))))
	spot.y = minf(maxf(spot.y, over * amount), _ceiling - 0.3)
	return spot

func _burst() -> void:
	var at := _soul.global_position
	_soul.queue_free()
	Spot.play_at(self, LAST_SOUND if last else BURST_SOUND, at)
	Fx.burst(self, at, 1.7 * sqrt(_might), 0.6, 7.0 * _might)
	Sparks.burst(self, at, int(60 * _might), 1.6, SPARK, SPARK_END, Vector3.ONE * 0.3, 2.5, 6.0, Vector3(0.0, -2.5, 0.0))
	_send_wave(at, 15.0 * _might, WAVE_SECONDS, 1.0)
	if last:
		create_tween().tween_callback(_send_wave.bind(at, 15.0 * _might, WAVE_SECONDS, 0.8)).set_delay(0.35)
	_glow(at)
	_drop_motes(at)
	_shake(0.03 * _might, 0.5)

func _send_wave(at: Vector3, reach: float, seconds: float, strength: float) -> void:
	var look := ShaderMaterial.new()
	look.shader = WAVE
	look.set_shader_parameter(&"source", at)
	var wave := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * reach * 2.2
	wave.mesh = box
	wave.material_override = look
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wave)
	wave.global_position = at
	var tween := create_tween().set_parallel()
	tween.tween_method(_set_shader.bind(look, &"radius"), 0.0, reach, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_shader.bind(look, &"strength"), strength, 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(wave.queue_free)

func _glow(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = _light.light_color
	light.light_energy = 6.0 * _might
	light.omni_range = 12.0 * _might
	add_child(light)
	light.global_position = at + Vector3.DOWN * 0.5
	var tween := create_tween()
	tween.tween_property(light, ^"light_energy", 0.0, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.queue_free)

func _drop_motes(at: Vector3) -> void:
	var motes := Fx.wisps(int(36 * _might), MOTE_SECONDS - 0.2, 0.11, 1.8)
	motes.one_shot = true
	motes.explosiveness = 0.85
	var motion := motes.process_material as ParticleProcessMaterial
	motion.direction = Vector3.DOWN
	motion.spread = 70.0
	motion.initial_velocity_min = 0.4
	motion.initial_velocity_max = 1.3
	motion.gravity = Vector3(0.0, -0.25, 0.0)
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.6
	motion.turbulence_noise_scale = 3.0
	add_child(motes)
	motes.global_position = at + Vector3.DOWN * 1.2

func _shake(strength: float, seconds: float) -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return
	var tween := create_tween()
	tween.tween_method(_shake_step.bind(strength), 1.0, 0.0, seconds)
	tween.tween_callback(_shake_step.bind(0.0, 0.0))

func _shake_step(left: float, strength: float) -> void:
	if is_instance_valid(_camera):
		_camera.v_offset = randf_range(-1.0, 1.0) * strength * left * left
