extends Node

signal finished

const Spot := preload("res://systems/audio/spot_sound.gd")
const Looks := preload("res://characters/enemies/boss/blow_looks.gd")
const Burst := preload("res://systems/combat/blow_burst.gd")
const Jolt := preload("res://characters/enemies/boss/blow_jolt.gd")
const STILL := 0.04
const HELD := 0.16
const SLOWEST := 0.22
const SLOW_UNTIL := 0.66
const SLOW_EASE := 0.4
const SHORTEST := 0.8
const LONGEST := 1.5
const SHOVE := 5.5
const REEL_PACE := 1.4
const KICK := 7.0
const NEAR := 6.0
const SURFACE := 0.7
const LENS := 11.0
const LENS_IN := 0.07
const LENS_OUT := 1.15
const VEIL := 0.8

static var _running: Node

var _boss: Boss
var _player: Player
var _look: Dictionary
var _time := 0.0
var _real_time := 0.0
var _shortest := SHORTEST
var _full_speed := 1.0
var _last_speed := 1.0
var _slow := false
var _struck := false
var _kills := false
var _lens := 0.0
var _veil: CanvasLayer
var _burst: Node3D
var _jolt: Jolt


func begin(boss: Boss, reels := true) -> void:
	_kills = true
	_set_up(boss)
	if reels:
		reel()
		_start_slow()


func end_phase(boss: Boss) -> void:
	_set_up(boss)
	_shortest = _look["breath"]
	_start_slow()


func reel() -> void:
	_boss.play_anim(&"stun", 0.06, REEL_PACE)
	if _boss.has_method(&"is_seated") and _boss.call(&"is_seated"):
		return
	var away := _away()
	if away.length() > 0.1 and away.length() < NEAR:
		away = away.normalized() * SHOVE
		_boss.velocity = Vector3(away.x, _boss.velocity.y, away.z)


func stop() -> void:
	_end_slow()
	_clear_view()
	queue_free()


func _set_up(boss: Boss) -> void:
	if is_instance_valid(_running):
		_running.stop()
	_running = self
	_boss = boss
	_player = boss.get_player() as Player
	_look = Looks.of(boss)
	boss.get_parent().add_child(self)


func _start_slow() -> void:
	_full_speed = Engine.time_scale
	_last_speed = _full_speed
	_slow = true
	Engine.time_scale = _full_speed * STILL
	_lens = _player.camera.fov
	_veil = Burst.veil(_look["flash"])
	add_child(_veil)


func _process(delta: float) -> void:
	if not is_instance_valid(_boss):
		stop()
		return
	_time += delta
	var real := delta * _full_speed / _last_speed
	_real_time += real
	if not _struck:
		_struck = true
		_strike()
	if is_instance_valid(_jolt):
		_jolt.tick(real)
	if not _player.is_alive():
		_slow = false
		_clear_view()
	if _slow:
		Engine.time_scale = _full_speed * _speed(_real_time)
		if _real_time >= SLOW_UNTIL + SLOW_EASE:
			_end_slow()
	if _veil != null:
		_show_view()
	_last_speed = Engine.time_scale
	if _time < _shortest or (_time < LONGEST and _slashing()):
		return
	_wipe_slash()
	_clear_view()
	_end_slow()
	finished.emit()
	queue_free()


func _speed(at: float) -> float:
	if at < HELD:
		return STILL
	return lerpf(SLOWEST, 1.0, smoothstep(SLOW_UNTIL, SLOW_UNTIL + SLOW_EASE, at))


func _show_view() -> void:
	var share := smoothstep(0.0, LENS_IN, _real_time) * (1.0 - smoothstep(SLOW_UNTIL * 0.6, LENS_OUT, _real_time))
	_player.camera.fov = _lens - LENS * share
	((_veil.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter(&"strength", VEIL * share)


func _clear_view() -> void:
	if _veil == null:
		return
	_veil.queue_free()
	_veil = null
	if is_instance_valid(_player):
		_player.camera.fov = _lens


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_end_slow()
		_clear_view()


func _exit_tree() -> void:
	if is_instance_valid(_jolt):
		_jolt.queue_free()
	_end_slow()
	_clear_view()


func _end_slow() -> void:
	if _slow:
		_slow = false
		Engine.time_scale = _full_speed
		_last_speed = _full_speed


func _away() -> Vector3:
	return (_boss.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)


func _trails() -> Array[SlashTrail]:
	return [_player.slash_effect.trail, _player.slash_effect.left_trail]


func _slashing() -> bool:
	return _trails().any(func(trail: SlashTrail) -> bool: return trail.visible)


func _wipe_slash() -> void:
	for trail in _trails():
		trail.end()
		trail.hide()


func _strike() -> void:
	var gap := _away()
	var toward := gap.normalized() if gap.length() > 0.1 else -_boss.global_basis.z
	var swings := _player.state_machine.current_state.name == &"Attack" and gap.length() <= NEAR
	var along := _player._striking_trail().direction() if swings else Vector3.ZERO
	if along == Vector3.ZERO:
		along = toward
	var at := _player._contact_point(_boss.hurtbox) if swings else _boss.global_position - toward * SURFACE
	at.y = _boss.global_position.y + float(_look["high"])
	_burst = Burst.spawn(_boss.get_parent(), at, along, _boss.global_position, _look)
	_jolt = Jolt.on(_boss, toward, _look["jolt"])
	_player._kick_camera(along, KICK)
	for sound: Array in _look["sounds"]:
		if sound[3] <= 0.0:
			_play(sound, at)
		else:
			create_tween().set_ignore_time_scale().tween_callback(_play.bind(sound, at)).set_delay(sound[3])
	if _kills and swings:
		var hit := _player.slash_effect.weapon_hit_sound
		Spot.play_at(_boss.get_parent(), hit if hit != null else _player.slash_effect.hit_sound, at)


func _play(sound: Array, at: Vector3) -> void:
	Spot.play_at(get_parent(), sound[0], at, 60.0, sound[1], sound[2])
