extends MeshInstance3D

const SeaLevel := preload("res://levels/map/sea_level.gd")
const HOUR := 3600.0
const HIGHEST := 2.0
const DEEPEST := 1.5
const FILM := 0.03
const FULL_DEPTH := 0.4
const THIN_POWER := 0.45
const RIPPLES := 12
## The player's share, villagers use the rest
const OWN_RIPPLES := 8
const RIPPLE_SECONDS := 1.6
const RIPPLE_SPEED := 0.85
const STEP := 0.6
const REST_SECONDS := 1.5
const DROPS := 7
const FINE_DROPS := 12
## Alpha is how solid a drop looks
const DROP_COLOR := Color(0.86, 0.95, 0.98, 0.5)
const BURST_COLOR := Color(1.0, 1.0, 1.0, 0.92)
const LEAP_DROPS := 16
const PLUNGE_SPEED := 2.2
const PLUNGE_FULL := 4.6
const PLUNGE_DROPS := 44
const LEAP_SPEED := 1.5
const LEAP_POWER := 0.5
const CROWN_SECONDS := 0.75
const RING_SECONDS := 1.5
const AIR: Array[StringName] = [&"sun_way", &"moon_way", &"air_top", &"air_low", &"air_glow", &"air_across", &"sun_look", &"moon_look", &"mood_top", &"mood_low"]

@export var drops: GPUParticles3D
@export var crown: MeshInstance3D
@export var plunge_sound: AudioStream

var _look: Material
var _fog := Vector4.ZERO
var _reach := Vector2.ZERO
var _ripples := PackedVector4Array()
var _next := 0
var _next_other := 0
var _player: Player
var _last := Vector3.ZERO
var _still := 0.0
var _dry := false
var _falling := false
var _fall := 0.0
var _ring := Vector4.ZERO
var _burst := 1.0
var _since := CROWN_SECONDS
var _voice: AudioStreamPlayer
var _level := SeaLevel.new()
var _clock := 0.0
var _spray: ShaderMaterial


func _ready() -> void:
	add_to_group(&"sea_water")
	process_mode = PROCESS_MODE_ALWAYS
	_ripples.resize(RIPPLES)
	_level.read(material_override as ShaderMaterial)
	_spray = (get_node(^"../Spray/Spray1") as GPUParticles3D).process_material


func _process(delta: float) -> void:
	var fresh := _look != material_override
	_look = material_override
	_clock = fmod(_clock + delta, HOUR)
	_look.set_shader_parameter(&"clock", _clock)
	_spray.set_shader_parameter(&"clock", _clock)
	_match_air(fresh)
	_match_sky()
	_wade(delta, fresh)


func surface(at: Vector3) -> float:
	return global_position.y + _level.height(Vector2(at.x, at.z), material_override as ShaderMaterial, _clock)


func is_wet(at: Vector3) -> bool:
	return at.y < global_position.y + HIGHEST and surface(at) - FILM > at.y


## A villager's foot. False if it stays dry
func step_in(at: Vector3, size: float) -> bool:
	if at.y > global_position.y + HIGHEST:
		return false
	var water := surface(at)
	var deep := water - FILM - at.y
	if deep <= 0.0 or deep > DEEPEST:
		return false
	_ripples[OWN_RIPPLES + _next_other] = Vector4(at.x, at.z, 0.12, 0.7 * size)
	_next_other = (_next_other + 1) % (RIPPLES - OWN_RIPPLES)
	if drops != null:
		_splash(Vector3(at.x, water, at.z), size)
	return true


func _match_air(fresh: bool) -> void:
	var air := get_world_3d().environment
	var fog := Vector4.ZERO
	var reach := Vector2.ZERO
	if air != null and air.fog_enabled and air.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		var tint := air.fog_light_color.srgb_to_linear() * air.fog_light_energy
		fog = Vector4(tint.r, tint.g, tint.b, 1.0)
		reach = Vector2(air.fog_density, air.fog_sky_affect)
	if fresh or fog != _fog or reach != _reach:
		_fog = fog
		_reach = reach
		_look.set_shader_parameter(&"fog_look", fog)
		_look.set_shader_parameter(&"fog_reach", reach)


func _match_sky() -> void:
	var air := get_world_3d().environment
	if air == null or air.sky == null or not air.sky.sky_material is ShaderMaterial:
		return
	var sky := air.sky.sky_material as ShaderMaterial
	for part in AIR:
		_look.set_shader_parameter(part, sky.get_shader_parameter(part))
	_look.set_shader_parameter(&"air_energy", air.background_energy_multiplier)


func _wade(delta: float, fresh: bool) -> void:
	var alive := fresh
	for index in RIPPLES:
		var ripple := _ripples[index]
		if ripple.w > 0.0:
			ripple.z += RIPPLE_SPEED * delta
			ripple.w = maxf(ripple.w - delta / RIPPLE_SECONDS, 0.0)
			_ripples[index] = ripple
			alive = true
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if not get_tree().paused:
		_spread(delta)
	if _player != null and not get_tree().paused:
		var at := _player.global_position
		var water := surface(at) if at.y < global_position.y + HIGHEST else global_position.y
		var deep := water - FILM - at.y
		_still += delta
		if _falling and deep > 0.0 and deep < DEEPEST and _fall > PLUNGE_SPEED and (_dry or _player.is_on_floor()):
			_falling = false
			var shallow := (water - global_position.y - _level.bed(Vector2(at.x, at.z))) / FULL_DEPTH
			_plunge(Vector3(at.x, water, at.z), clampf(_fall / PLUNGE_FULL, 0.6, 1.6) * lerpf(THIN_POWER, 1.0, clampf(shallow, 0.0, 1.0)))
		if not _dry and deep <= 0.0 and _player.velocity.y > LEAP_SPEED:
			_leap(Vector3(at.x, water, at.z))
		_dry = deep <= 0.0
		_falling = _falling or _dry or _player.velocity.y > LEAP_SPEED
		_fall = -_player.velocity.y
		var moved := Vector2(at.x - _last.x, at.z - _last.z).length() > STEP
		if deep > 0.0 and deep < DEEPEST and (moved or _still > REST_SECONDS):
			_ripples[_next] = Vector4(at.x, at.z, 0.18, 1.0 if moved else 0.45)
			_next = (_next + 1) % OWN_RIPPLES
			_still = 0.0
			_last = at
			alive = true
			if moved and drops != null:
				_splash(Vector3(at.x, water, at.z))
	if alive:
		_look.set_shader_parameter(&"ripples", _ripples)


func _plunge(at: Vector3, power: float) -> void:
	_burst = power
	_since = 0.0
	_ring = Vector4(at.x, at.z, 0.35 * power, 1.0)
	_sound(power)
	if crown != null:
		crown.global_position = at
		crown.set_instance_shader_parameter(&"turn", randf() * TAU)
		crown.set_instance_shader_parameter(&"power", power)
		crown.show()
	if drops == null:
		return
	drops.global_position = at
	for index in PLUNGE_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var tall := index % 4 == 0
		var out := way * (randf_range(0.2, 0.7) if tall else randf_range(1.0, 2.3))
		var lift := randf_range(3.4, 5.2) if tall else randf_range(1.8, 3.6)
		_drop(way * randf_range(0.05, 0.3) * power, (out + Vector3.UP * lift) * sqrt(power), randf_range(1.1, 2.9) * power, BURST_COLOR)


func _leap(at: Vector3) -> void:
	_sound(LEAP_POWER)
	if drops != null:
		_splash(at)
		for index in LEAP_DROPS:
			var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			_drop(way * randf_range(0.05, 0.25), way * randf_range(0.3, 1.0) + Vector3.UP * randf_range(1.6, 3.4), randf_range(0.9, 1.9), BURST_COLOR)


func _sound(power: float) -> void:
	if plunge_sound == null:
		return
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.bus = &"SFX"
		add_child(_voice)
	_voice.stream = plunge_sound
	_voice.volume_linear = 0.35 + 0.65 * minf(power, 1.0)
	_voice.play()


func _spread(delta: float) -> void:
	if _ring.w > 0.0:
		_ring.z += _burst * 1.5 * _ring.w * delta
		_ring.w = maxf(_ring.w - delta / RING_SECONDS, 0.0)
		_look.set_shader_parameter(&"splash", _ring)
	if crown != null and crown.visible:
		_since += delta
		crown.set_instance_shader_parameter(&"age", minf(_since / CROWN_SECONDS, 1.0))
		crown.visible = _since < CROWN_SECONDS
		var spot := crown.global_position
		crown.global_position.y = maxf(surface(spot), global_position.y + _level.bed(Vector2(spot.x, spot.z)))


func _splash(at: Vector3, size := 1.0) -> void:
	drops.global_position = at
	for index in DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_drop(way * randf_range(0.1, 0.3) * size, (way * randf_range(0.4, 1.1) + Vector3.UP * randf_range(1.2, 2.4)) * sqrt(size), randf_range(0.5, 1.2) * size)
	for index in FINE_DROPS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_drop(way * randf_range(0.05, 0.25) * size, (way * randf_range(0.5, 1.5) + Vector3.UP * randf_range(1.4, 2.9)) * sqrt(size), randf_range(0.25, 0.5))


func _drop(from: Vector3, speed: Vector3, size: float, color := DROP_COLOR) -> void:
	var spot := Transform3D(Basis.from_scale(Vector3.ONE * size), drops.global_position + from)
	drops.emit_particle(spot, speed, color, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR)
