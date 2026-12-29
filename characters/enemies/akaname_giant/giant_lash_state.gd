extends State

enum Step { DUCK, LASH, RISE, HIDE, PULL, DAZE }

const Tongue := preload("res://characters/enemies/akaname_giant/giant_tongue.gd")
const Pose := preload("res://characters/enemies/akaname_giant/giant_pose.gd")
const REAR_FROM := 2.98
const REAR_TO := 3.3
const REAR_LONG := 0.45
const FALL_LONG := 0.36
const IN_TUB := 0.6
const FINGERS_IN := 0.6
const DUCK_LONG := REAR_LONG + FALL_LONG + FINGERS_IN
const OUT_LONG := 0.6
const FACES_HIM := 3.6
const RISE_FROM := 2.55
const RISE_TO := 3.4
const RISE_PACE := 1.3
const RISE_LONG := OUT_LONG + (RISE_TO - RISE_FROM) / RISE_PACE
const ROUNDS: Array[int] = [2, 3]
const FIRST_HIDE := 0.45
const HIDE_LONG := 1.35
const HIDE_MOST := 3.0
const HOP_LONG := 0.4
const HOP_HIGH := 0.13
const HOP_SPEED := 5.5
const NEAR := 3.4
const FAR := 5.5
const HIDE_TURN := 3.2
const STIRS := 0.3
const PULL_LONG := 0.45
const DAZE_LONG := 0.9
const SPENT := 2.6
const PARRIED := 3.4
const WARNINGS: Array[float] = [1.05, 0.62, 0.9]
const HANDS_LONG := 0.6
const LOCK := 0.32
const LASH_LONG := 0.16
const LIES := 0.12
const LAST_LIES := 0.7
const REEL := 0.3
const TUB_AHEAD := Pose.TUB_AHEAD
const TUB_RADIUS := 0.92
const PEEK := 0.8
const LURKS := 0.3
const PEERS := 0.65
const GAP := 0.09
const AIM_EASE := 8.0
const AIM_RATE := 4.5
const OPEN := 0.44
const AJAR := 0.2
const FEET := 0.45
const SHRINK := 9.0

var _step: Step = Step.DUCK
var _elapsed: float = 0.0
var _round: int = 0
var _count: int = 0
var _yaw: float = 0.0
var _mark_yaw: float = 0.0
var _hit: bool = false
var _done: bool = false
var _shut: bool = false
var _mark_turn: float = 0.0
var _lies: float = 0.0
var _spent: float = SPENT
var _hide_for: float = 0.0
var _hops: int = 0
var _reach: float = 0.0
var _from: Array[float] = [0.0, 0.0, 0.0]
var _attack: GiantAttack

func enter(_previous_state: State) -> void:
	_attack = actor.lash_attack
	actor.use_attack(_attack)
	_step = Step.DUCK
	_elapsed = 0.0
	_round = 0
	_count = 0
	_yaw = 0.0
	_shut = false
	_spent = SPENT
	actor.velocity = Vector3.ZERO
	if actor.sits_in_tub():
		_shut = true
		actor.wake_in_tub()
		_start_hide(FIRST_HIDE + DUCK_LONG)
		return
	actor.play_anim(&"entrance", 0.2, (REAR_TO - REAR_FROM) / REAR_LONG)
	actor.anim_player.seek(REAR_FROM, true)
	actor.play_sound(actor.warn_sound)

func physics_update(delta: float) -> void:
	if actor.get_player() == null or (actor.player_gone() and not actor.player_is_down()):
		actor.give_up_chase()
		return
	actor.apply_gravity(delta)
	if _step != Step.HIDE:
		actor.stop_moving()
	_elapsed += delta
	match _step:
		Step.DUCK:
			_duck()
		Step.HIDE:
			_hide(delta)
		Step.LASH:
			_lash(delta)
		Step.PULL:
			_pull()
		Step.DAZE:
			_daze()
		Step.RISE:
			_rise(delta)
	actor.move_and_slide()

func is_shut() -> bool:
	return _shut and _step != Step.RISE

func _duck() -> void:
	var fell := _elapsed - REAR_LONG
	actor.pose.grip = smoothstep(0.0, REAR_LONG, _elapsed)
	if fell < 0.0:
		return
	actor.duck(clampf(fell / FALL_LONG, 0.0, 1.0))
	actor.pose.grip = 1.0
	if fell < FALL_LONG:
		_hold_clip(lerpf(REAR_TO, RISE_FROM, pow(fell / FALL_LONG, 1.7)))
		return
	if not _shut:
		_shut = true
		_hold_clip(IN_TUB)
		actor.shut_tub()
	var after := fell - FALL_LONG
	actor.pose.hop = 0.2 * absf(sin(after * 13.0)) * exp(-after * 9.0)
	var gone := clampf(inverse_lerp(FINGERS_IN * 0.25, FINGERS_IN, after), 0.0, 1.0)
	actor.pose.grip = 1.0 - gone
	actor.pose.open = AJAR * (1.0 - smoothstep(0.75, 1.0, gone)) * smoothstep(0.0, 0.12, after)
	if after >= FINGERS_IN:
		_start_hide(FIRST_HIDE)

func _start_hide(seconds: float) -> void:
	_step = Step.HIDE
	_elapsed = 0.0
	_hide_for = seconds
	_hops = 0
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
	actor.spatter(false)
	actor.tongue.release()
	actor.pose.grip = 0.0
	actor.pose.peek = 0.0
	actor.pose.open = 0.0

func _hide(delta: float) -> void:
	var gap: float = actor.player_in(0.0).distance_to(_tub())
	var down: bool = actor.player_is_down()
	var hop := fmod(_elapsed, HOP_LONG) / HOP_LONG
	var moves := gap > NEAR and not down and (_elapsed < _hide_for - STIRS or gap > FAR)
	if not moves and hop < 0.1:
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	if moves:
		var way: Vector3 = ((actor.player_in(0.0) - _tub()) * Vector3(1.0, 0.0, 1.0)).normalized()
		var speed: float = HOP_SPEED * sin(PI * hop) if actor.can_step_toward(way) else 0.0
		actor.velocity.x = way.x * speed
		actor.velocity.z = way.z * speed
	else:
		actor.velocity.x *= 0.7
		actor.velocity.z *= 0.7
	var turn := HIDE_TURN * delta * (0.0 if down else 1.0)
	_yaw += clampf(angle_difference(_yaw, _wanted()), -turn, turn)
	actor.pose.yaw = _yaw
	actor.pose.hop = HOP_HIGH * sin(PI * hop) if moves else move_toward(actor.pose.hop, 0.0, delta)
	actor.pose.open = 0.05 * sin(PI * hop) if moves else 0.02 * absf(sin(_elapsed * 3.0))
	var hops := floori(_elapsed / HOP_LONG)
	if moves and hops > _hops:
		_hops = hops
		actor.bump_tub()
	if down:
		return
	if _elapsed >= _hide_for and (gap <= FAR or _elapsed >= HIDE_MOST):
		_count = 0
		_warn()

func hide_away() -> void:
	_leave_open(Step.PULL)

func daze() -> void:
	_spent = PARRIED
	_leave_open(Step.DAZE)

func slap_tongue() -> void:
	if _step == Step.LASH and _hit:
		_lies = clampf(_elapsed - WARNINGS[_count], LASH_LONG, _lies)

func _leave_open(step: Step) -> void:
	_from = [actor.pose.peek, actor.pose.open, actor.pose.grip]
	_step = step
	_elapsed = 0.0
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
	actor.spatter(false)

func _pull() -> void:
	var k := clampf(_elapsed / PULL_LONG, 0.0, 1.0)
	actor.pose.peek = _from[0] * (1.0 - smoothstep(0.0, 0.7, k))
	actor.pose.grip = _from[2] * (1.0 - smoothstep(0.0, 0.9, k))
	actor.pose.open = _from[1] * (1.0 - smoothstep(0.75, 1.0, k))
	if k < 0.7 and actor.tongue.is_held():
		_lay(lerpf(_reach, 0.05, smoothstep(0.0, 0.6, k)), 0.1 * k)
	else:
		actor.tongue.release()
	if k >= 1.0:
		actor.bump_tub()
		_start_hide(HIDE_LONG)

func _daze() -> void:
	var sway := sin(_elapsed * 5.0)
	actor.pose.peek = lerpf(_from[0], PEERS, smoothstep(0.0, 0.25, _elapsed)) + 0.05 * sway
	actor.pose.open = lerpf(_from[1], OPEN, smoothstep(0.0, 0.25, _elapsed))
	actor.pose.shake = 0.5 * sway
	_lay(_reach, 0.0, 1.0)
	if _elapsed >= DAZE_LONG:
		_stand_up(0.0)

func _end_round() -> void:
	_round += 1
	if _round < ROUNDS.size():
		_leave_open(Step.PULL)
	else:
		_stand_up(0.0)

func _hold_clip(at: float) -> void:
	if actor.anim_player.current_animation != &"entrance" or actor.anim_player.get_playing_speed() != 0.0:
		actor.play_anim(&"entrance", 0.0, 0.0)
	actor.anim_player.seek(at, true)

func _rise(delta: float) -> void:
	actor.tongue.release()
	var up := _elapsed - OUT_LONG
	if up < 0.0:
		_turn_with_tub(delta)
		var k := _elapsed / OUT_LONG
		actor.pose.peek = move_toward(actor.pose.peek, 0.2, 0.06)
		actor.pose.grip = maxf(actor.pose.grip, k)
		actor.pose.open = maxf(AJAR * smoothstep(0.0, 0.25, k), actor.pose.open - 0.02)
		actor.pose.hop = 0.03 * absf(sin(k * 12.0))
		return
	actor.pose.hop = 0.0
	actor.duck(1.0 - clampf(up * RISE_PACE / (RISE_TO - RISE_FROM), 0.0, 1.0))
	_hold_clip(minf(RISE_FROM + up * RISE_PACE, RISE_TO))
	if _elapsed >= RISE_LONG:
		if actor.wants_shift():
			state_machine.change_state(&"Chase")
		else:
			actor.stun_for(_spent)

func _stand_up(from: float) -> void:
	_step = Step.RISE
	_elapsed = from
	actor.start_lash_cooldown()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
	actor.spatter(false)
	actor.pose.shake = 0.0
	var middle := _tub()
	actor.rotation.y += _yaw
	actor.global_position = middle + actor.global_basis.z * TUB_AHEAD
	actor.reset_physics_interpolation()
	_yaw = 0.0
	actor.pose.yaw = 0.0
	actor.play_sound(actor.rise_sound)

func _turn_with_tub(delta: float) -> void:
	var middle := _tub()
	actor.rotation.y += clampf(_wanted(), -FACES_HIM * delta, FACES_HIM * delta)
	actor.global_position = middle + actor.global_basis.z * TUB_AHEAD

func _warn() -> void:
	_mark_yaw = _wanted(WARNINGS[_count])
	_mark_turn = 0.0
	_step = Step.LASH
	_elapsed = 0.0
	_hit = false
	_done = false
	if _count == 0:
		actor.play_sound(actor.warn_sound)
	actor.marker.show_area(_attack, WARNINGS[_count], WARNINGS[_count] + LASH_LONG)
	_turn_mark()

func can_break_off() -> bool:
	return _step in [Step.DUCK, Step.HIDE, Step.PULL, Step.DAZE] or (_step == Step.LASH and (not _hit or _done))

func break_off() -> void:
	if _step == Step.DUCK and not _shut:
		_elapsed = OUT_LONG + (1.0 - clampf((_elapsed - REAR_LONG) / FALL_LONG, 0.0, 1.0)) * (RISE_LONG - OUT_LONG)
		_step = Step.RISE
		return
	_stand_up(0.0)

func _tub() -> Vector3:
	return actor.global_position - actor.global_basis.z * TUB_AHEAD

func _wanted(ahead := 0.25) -> float:
	var spot: Vector3 = actor.player_in(ahead) - _tub()
	return angle_difference(actor.rotation.y, atan2(-spot.x, -spot.z))

func _aim(delta: float) -> void:
	var off := angle_difference(_mark_yaw, _wanted(WARNINGS[_count] - _elapsed))
	_mark_turn = actor.steer(_mark_turn, off, delta)
	_mark_yaw += _mark_turn * delta

func _turn_mark() -> void:
	actor.marker.rotation.y = _mark_yaw
	actor.marker.position = Vector3.FORWARD * TUB_AHEAD
	actor.turn_hitbox(_mark_yaw, TUB_AHEAD)

func _lash(delta: float) -> void:
	actor.pose.hop = move_toward(actor.pose.hop, 0.0, delta)
	var at := WARNINGS[_count]
	if _elapsed < at:
		if _elapsed < at - LOCK:
			_aim(delta)
			_turn_mark()
		_yaw += clampf(angle_difference(_yaw, _mark_yaw) * AIM_EASE, -AIM_RATE, AIM_RATE) * delta
		actor.pose.yaw = _yaw
		actor.set_warning(_elapsed / at)
		var out := smoothstep(0.0, 0.4, _elapsed)
		var pull := smoothstep(at - 0.25, at, _elapsed)
		actor.pose.open = lerpf(AJAR if _count > 0 else 0.0, 0.32, out) + 0.12 * pull
		actor.pose.grip = maxf(actor.pose.grip, minf(_elapsed / HANDS_LONG, 1.0))
		actor.pose.peek = LURKS * (1.0 if _count > 0 else out)
		_reach = lerpf(0.1, PEEK, out) * (1.0 - 0.6 * pull)
		_lay(_reach, 0.25 + 0.3 * pull)
		return
	if not _hit:
		_hit = true
		_lies = LASH_LONG + (LAST_LIES if _count + 1 >= ROUNDS[_round] else LIES)
		_yaw = _mark_yaw
		actor.pose.yaw = _yaw
		actor.hitbox.activate()
		actor.spatter(true)
		actor.play_sound(_attack.strike_sound)
	var after := _elapsed - at
	if after >= LASH_LONG and not _done:
		_done = true
		actor.hitbox.deactivate()
		actor.spatter(false)
		actor.set_warning(0.0)
	var last := _count + 1 >= ROUNDS[_round]
	var most: float = _attack.near_edge + _attack.length - TUB_RADIUS
	var back := smoothstep(_lies, _lies + REEL, after)
	actor.pose.peek = lerpf(LURKS, PEERS, smoothstep(0.0, 0.08, after)) if after < LASH_LONG else lerpf(PEERS, LURKS, back)
	actor.pose.open = lerpf(OPEN, AJAR, back)
	if after < LASH_LONG:
		_reach = lerpf(PEEK * 0.4, most, smoothstep(0.0, 0.05, after))
		_lay(_reach, 0.0)
	else:
		_reach = minf(lerpf(most, 0.1, back), move_toward(_reach, minf(_reach, _room(most)), SHRINK * delta))
		_lay(_reach, 0.0, minf((after - LASH_LONG) * 4.0, 1.0) * (1.0 - back))
	if after >= _lies + REEL:
		_count += 1
		if last:
			_end_round()
		else:
			_warn()

func _room(most: float) -> float:
	var way: Vector3 = actor.global_basis * Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var off: Vector3 = (actor.player_in(0.0) - _tub()) * Vector3(1.0, 0.0, 1.0)
	if off.dot(way) <= TUB_RADIUS or absf(off.cross(way).y) > FEET:
		return most
	return clampf(off.dot(way) - TUB_RADIUS - FEET, 0.3, most)

func _lay(reach: float, lift: float, limp: float = 0.0) -> void:
	var way: Vector3 = actor.global_basis * Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var side := way.cross(Vector3.UP)
	var rim: Vector3 = _tub() + way * TUB_RADIUS
	var lips: Vector3 = actor.lips()
	var near := maxf((lips - rim).dot(way), 0.0) + 0.22 * (1.0 - lift)
	reach = maxf(reach, near + 0.06)
	var line: PackedVector3Array = [actor.tongue.mouth(), lips]
	for i in range(1, 9):
		var k := i / 8.0
		var sway := sin(k * 7.0 - _elapsed * 9.0) * 0.06 * k * minf(reach, 2.0) * (1.0 + limp)
		var ripple := 0.07 * limp * maxf(sin(k * 9.0 - _elapsed * 11.0), 0.0) * k
		line.append(rim + way * lerpf(near, reach, k) + side * sway * (0.4 if _hit else 1.0) + Vector3.UP * (GAP + lift * k * k + ripple))
	actor.tongue.follow(Tongue.smooth(line, 4))

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
	actor.spatter(false)
	actor.tongue.release()
	actor.pose.rest()
	actor.duck(0.0)
