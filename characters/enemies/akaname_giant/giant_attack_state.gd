extends "res://characters/enemies/boss/arena_attack_state.gd"

const REAIM := 0.3
const LATER_TURN := 0.4
const LOCK := 0.42
const PANTS_AFTER := 0.1
const PANTS := 1.9
const TONGUE_FROM := 0.09
const TONGUE_OUT := 0.05
const TONGUE_LIES := 0.08
const TONGUE_REEL := 0.22
const TONGUE_AGAIN := 0.14
const TONGUE_SHORT := 1.6
const TONGUE_ARC := 0.7

var _windows: Array[Vector2] = []
var _hit: int = 0
var _swing: float = 0.0
var _lash := Vector2.ZERO
var _lash_from := Vector3.ZERO
var _lash_yaw: float = 0.0

func _start(chained: bool) -> void:
	super(chained)
	var pace: float = actor.current_pace
	_hit = 0
	_windows = _attack.windows(pace)
	_turn_until = 0.0 if actor.aims_ahead else minf(_attack.when(_attack.turn_time(), pace), _windows[0].x - LOCK)
	if _attack.warning > 0.0:
		actor.restart_anim(actor.attack_anim, _attack.hit_start / _attack.warning, 0.12)
	actor.play_sound(actor.warn_sound)
	actor.watch_hero(not _attack.uses_tongue)
	_drop_tongue()
	_show_next()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if _hit < _windows.size():
		_aim(delta)
	elif player != null and actor.combo_turn_rate > 0.0 and not _combo_checked:
		actor.turn_toward(player.global_position, actor.combo_turn_rate, delta)
	_lunge(player)
	actor.move_and_slide()
	_elapsed += delta
	_lay_tongue()
	if actor.ends_opening and not has_hits_left() and _elapsed >= _windows[-1].y + PANTS_AFTER:
		actor.stun_for(PANTS)
		return
	if _hit < _windows.size():
		_strike()
	elif not _combo_checked and _elapsed >= _windows[-1].y + actor.combo_delay:
		_combo_checked = true
		if actor.wants_combo(_combo) and actor.has_melee_attacks():
			actor.choose_combo_attack()
			_combo += 1
			_start(true)
			return
	if _elapsed >= actor.attack_duration:
		state_machine.change_state(&"Chase")

## A straight lash lies exactly on its mark. His clip alone leaves it, more so when he looks after the hero
func _lay_tongue() -> void:
	if not _attack.uses_tongue or _attack.area != BossAttack.Area.STRIP:
		return
	if has_hits_left() and _elapsed >= _windows[_hit].x - TONGUE_FROM:
		_lash = _windows[_hit]
		_lash_from = actor.marker.global_position
		_lash_yaw = _aim_yaw + _beside
	if _lash == Vector2.ZERO:
		return
	var since := _elapsed - _lash.x
	var after := since - (_lash.y - _lash.x)
	var back := after / TONGUE_AGAIN if has_hits_left() else (after - TONGUE_LIES) / TONGUE_REEL
	if back >= 1.0:
		_drop_tongue()
		return
	var out := smoothstep(-TONGUE_OUT, TONGUE_OUT, since)
	var reach := lerpf(TONGUE_SHORT, _attack.near_edge + _attack.length, out * (1.0 - smoothstep(0.0, 1.0, back)))
	actor.lay_tongue(_lash_from, _lash_yaw, reach, TONGUE_ARC * (1.0 - out))

func _drop_tongue() -> void:
	_lash = Vector2.ZERO
	actor.tongue.release()

func _aim(delta: float) -> void:
	actor.set_warning(clampf(_elapsed / _windows[0].x, 0.0, 1.0))
	_creep((_windows[_hit].x - _elapsed) * actor.attack_lead, delta)
	_turn_to_mark()

func _creep(ahead: float, delta: float) -> void:
	if _elapsed >= _creeps_until:
		return
	_swing = actor.steer(_swing, angle_difference(_aim_yaw, _wanted_yaw(ahead)), delta)
	_aim_yaw += _swing * delta
	actor.marker.global_rotation.y = _aim_yaw + _beside

func _strike() -> void:
	var window := _windows[_hit]
	if not _hit_active and _elapsed >= window.x:
		_hit_active = true
		if _hit == 0 and _attack.warning > 0.0:
			actor.play_anim(actor.attack_anim, 0.0, actor.current_pace)
		actor.hitbox.activate()
		actor.spatter(_attack.uses_tongue)
		actor.on_strike(_attack)
	elif _hit_active and _elapsed >= window.y:
		_hit_active = false
		actor.hitbox.deactivate()
		actor.spatter(false)
		_hit += 1
		if _hit < _windows.size():
			_show_next()
		else:
			actor.set_warning(0.0)

func has_hits_left() -> bool:
	return _hit < _windows.size()

func can_break_off() -> bool:
	return not _hit_active and (_hit >= _windows.size() or _windows[_hit].x - _elapsed > 0.1)

func _show_next() -> void:
	var window := _windows[_hit]
	var yaw: float = _attack.angle(_hit)
	var first := _hit == 0
	_swing = 0.0
	var turns_for: float = _turn_until if first else maxf(window.x - REAIM - _elapsed, 0.0)
	_aim_once((window.x - _elapsed) * actor.attack_lead, turns_for, _attack.turn_rate * (1.0 if first else LATER_TURN), yaw)
	actor.turn_hitbox(yaw)
	actor.marker.show_area(_attack, window.x - _elapsed, window.y - _elapsed)
	_lay_mark()

func exit() -> void:
	super()
	actor.watch_hero(true)
	_drop_tongue()
	actor.ends_opening = false
	actor.spatter(false)
	actor.set_warning(0.0)
