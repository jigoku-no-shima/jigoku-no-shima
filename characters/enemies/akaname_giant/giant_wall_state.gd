extends State

enum Step { RUN, JUMP, CLIMB, TURN, FLOOD, SPIT, CLING, DROP, LAND }

const LEAP_GAP := 2.6
const CLING_GAP := 1.1
const LEAP_LONG := 1.2
const LEAP_FROM := 0.43
const LEAP_TO := 0.73
const CLIMB_SPEED := 3.1
const TURN_LONG := 1.2
const PUSH_OFF := 0.53
const LAND_EARLY := 0.1
const LAND_LONG := 1.6
const HURRY := 1.6
const FLEES := 1.5
const FLEE_SPEED := 8.5
const ARRIVED := 0.35
const LONGEST_RUN := 3.0
const BLOCKED := 0.3
const TURN_RATE := 540.0
const FAIR_LOCK := 0.65
const LEAD := 0.5
const CLEAR := 1.3
const SHOVE_SPEED := 7.0
const FLOOD_LONG := 3.0
const SPEW_FROM := 0.6
const SPEW_TO := 2.6
const FALLS_FOR := 0.8
const SPITS: Array[float] = [0.75, 1.5, 2.25]
const SPIT_LONG := 2.6
const BREATH := 0.55
const JERK := 0.09
const SPIT_FLIGHT := 1.05
const SPIT_LEAD := 0.35

var _step: Step = Step.RUN
var _elapsed: float = 0.0
var _pace: float = 1.0
var _speed: float = 8.0
var _wall: Node3D
var _floor: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _hit_in: float = 0.0
var _hit_active: bool = false
var _player: PhysicsBody3D
var _next: int = 0
var _held_up: float = 0.0
var _spots: Array[Vector3] = []
var _spew: Node3D

func enter(_previous_state: State) -> void:
	_wall = actor.pick_wall()
	_pace = FLEES if actor.wants_flood() else HURRY * actor.attack_rate()
	_speed = FLEE_SPEED if actor.wants_flood() else actor.crawl_speed
	_hit_active = false
	_held_up = 0.0
	actor.start_wall_cooldown()
	_go(Step.RUN)

func physics_update(delta: float) -> void:
	_elapsed += delta
	match _step:
		Step.RUN:
			_run(delta)
		Step.JUMP:
			_face(-_wall.global_basis.z, delta)
			_slide(LEAP_GAP, CLING_GAP, inverse_lerp(LEAP_FROM, LEAP_TO, _elapsed * _pace))
			if _elapsed * _pace >= LEAP_LONG:
				_go(Step.CLIMB)
		Step.CLIMB:
			actor.global_position.y = minf(actor.global_position.y + CLIMB_SPEED * _pace * delta, _floor + actor.climb_height)
			if actor.global_position.y >= _floor + actor.climb_height - 0.01:
				_go(Step.TURN)
		Step.TURN:
			if _elapsed * _pace >= TURN_LONG:
				_go(Step.FLOOD if actor.wants_flood() else Step.SPIT)
		Step.FLOOD:
			_flood()
		Step.SPIT:
			_spit()
		Step.CLING:
			if _elapsed >= actor.cling_time / actor.attack_rate():
				_go(Step.DROP)
		Step.DROP:
			_fall(delta)
		Step.LAND:
			actor.apply_gravity(delta)
			actor.stop_moving()
			actor.move_and_slide()
			_shove(delta)
			if _hit_active and _hit_in <= -0.16:
				_hit_active = false
				actor.hitbox.deactivate()
			if _elapsed * actor.attack_rate() >= LAND_LONG:
				state_machine.change_state(&"Chase")
	if _step >= Step.CLING:
		_track(delta)

func _go(step: Step) -> void:
	if step == Step.CLING:
		actor.pose.calm()
		actor.tongue.tucked = false
	_step = step
	_elapsed = 0.0
	match step:
		Step.RUN:
			actor.play_anim(&"crawl", 0.15, _speed / actor.crawl_feet_speed)
		Step.JUMP:
			_floor = actor.global_position.y
			actor.velocity = Vector3.ZERO
			_pass_player()
			actor.play_anim(&"wall_jump", 0.12, _pace)
			actor.play_sound(actor.climb_sound)
		Step.CLIMB:
			actor.play_anim(&"climb", 0.05, _pace)
		Step.TURN:
			actor.play_anim(&"wall_turn", 0.1, _pace)
		Step.FLOOD, Step.SPIT:
			actor.rotation.y = atan2(-_wall.global_basis.z.x, -_wall.global_basis.z.z)
			actor.play_anim(&"cling", 0.0)
			_next = 0
			if step == Step.FLOOD:
				actor.begin_flood()
				_spots = actor.flood_spots()
				actor.play_sound(actor.warn_sound)
		Step.CLING:
			actor.use_attack(actor.drop_attack)
			_hit_in = actor.cling_time / actor.attack_rate() + PUSH_OFF / _pace + actor.fall_time
			_to = _landing()
			actor.marker.show_circle(0.0, actor.drop_attack.radius, _hit_in, _hit_in + 0.16, false, true)
			actor.marker.global_position = _to
		Step.DROP:
			_from = actor.global_position
			actor.play_anim(&"drop", 0.1, _pace)
			actor.play_sound(actor.fall_sound)

func can_break_off() -> bool:
	return actor.wants_break() and (_step == Step.RUN or (_step == Step.LAND and not _hit_active))

func is_flooding() -> bool:
	return _step == Step.FLOOD

func _breathe(until: float) -> void:
	var left := until - _elapsed
	var full := smoothstep(BREATH, BREATH * 0.3, left) if left > 0.0 else 0.0
	actor.pose.gulp = lerpf(actor.pose.gulp, full, 0.5)
	actor.pose.shake = 0.12 * sin(_elapsed * 60.0) * smoothstep(0.25, 0.0, left) if left > 0.0 else 0.0

func _flood() -> void:
	actor.set_warning(clampf(_elapsed / SPEW_FROM, 0.0, 1.0) if _elapsed < SPEW_TO else 0.0)
	actor.tongue.tucked = true
	var pours := _spew != null
	_breathe(SPEW_FROM)
	actor.pose.jerk = lerpf(actor.pose.jerk, 0.9 + 0.12 * sin(_elapsed * 23.0) if pours else 0.0, 0.3)
	if pours:
		actor.pose.shake = 1.1 * sin((_elapsed - SPEW_FROM) * 3.4)
		_spew.global_position = actor.mouth()
		_spew.rotation.y = -actor.pose.shake * 0.5
	if _spew == null and _elapsed >= SPEW_FROM and _elapsed < SPEW_TO:
		_spew = actor.start_spew()
	elif _spew != null and _elapsed >= SPEW_TO:
		actor.stop_spew(_spew)
		_spew = null
	if _next < _spots.size() and _elapsed >= SPEW_FROM + FALLS_FOR + 0.28 * _next:
		actor.slime.pour(_spew.lands_at(), _spots[_next], randf_range(2.1, 2.6), actor.slime_life)
		_next += 1
	if _elapsed >= FLOOD_LONG:
		_go(Step.CLING)

func _spit() -> void:
	actor.tongue.tucked = true
	_breathe(SPITS[_next] if _next < SPITS.size() else 0.0)
	var since := _elapsed - SPITS[_next - 1] if _next > 0 else INF
	var next := SPITS[_next] - _elapsed if _next < SPITS.size() else INF
	actor.pose.jerk = maxf(smoothstep(JERK, 0.0, next), 1.0 - smoothstep(0.08, 0.34, since))
	if _next < SPITS.size():
		actor.set_warning(clampf(1.0 - (SPITS[_next] - _elapsed) / 0.35, 0.0, 1.0))
		if _elapsed >= SPITS[_next]:
			var spot: Vector3 = actor.inside_arena(actor.player_in(SPIT_LEAD * _next / 2.0))
			spot.y = _floor
			actor.spit_at(actor.mouth(), spot, SPIT_FLIGHT)
			_next += 1
	else:
		actor.set_warning(0.0)
	if _elapsed >= SPIT_LONG or actor.wants_break():
		_go(Step.CLING)

func _run(delta: float) -> void:
	var foot: Vector3 = actor.wall_spot(_wall, LEAP_GAP)
	actor.apply_gravity(delta)
	actor.move_toward_point(foot, _speed)
	actor.move_and_slide()
	_held_up = 0.0 if actor.is_moving() else _held_up + delta
	if _held_up >= BLOCKED and _player == null:
		_pass_player()
	if actor.horizontal_distance_to(foot) <= ARRIVED:
		_go(Step.JUMP)
	elif _elapsed >= LONGEST_RUN:
		state_machine.change_state(&"Flood" if actor.wants_flood() else &"Chase")

func _pass_player() -> void:
	_player = actor.get_player() as PhysicsBody3D
	if _player != null:
		actor.add_collision_exception_with(_player)

func _slide(from: float, to: float, share: float) -> void:
	var spot: Vector3 = actor.wall_spot(_wall, lerpf(from, to, clampf(share, 0.0, 1.0)))
	spot.y = _floor
	actor.global_position = actor.global_position.lerp(spot, 0.3)

func _face(way: Vector3, delta: float) -> void:
	actor.turn_toward(actor.global_position + way, TURN_RATE, delta)

func _landing() -> Vector3:
	var spot: Vector3 = actor.inside_arena(actor.player_in(minf(_hit_in, LEAD)))
	spot.y = _floor
	return spot

func _track(delta: float) -> void:
	_hit_in -= delta
	if _hit_in > FAIR_LOCK:
		_to = actor.marker.glide_to(_landing(), delta)
	if _hit_in > 0.0:
		actor.set_warning(1.0 - clampf(_hit_in, 0.0, 1.0))

func _fall(delta: float) -> void:
	var t := clampf((_elapsed - PUSH_OFF / _pace) / actor.fall_time, 0.0, 1.0)
	if t > 0.0:
		var spot := _from.lerp(_to, t)
		spot.y = _floor + (_from.y - _floor) * (1.0 - t * t)
		actor.global_position = spot
		_face(actor.player_in(0.0) - spot, delta)
	if _hit_in <= LAND_EARLY and actor.anim_player.current_animation != &"land":
		actor.play_anim(&"land", 0.06, 1.0)
	if t >= 1.0:
		_hit_active = true
		actor.velocity = Vector3.ZERO
		actor.set_warning(0.0)
		actor.hitbox.activate()
		actor.on_strike(actor.drop_attack)
		_step = Step.LAND
		_elapsed = 0.0

func _shove(delta: float) -> void:
	if _player == null:
		return
	var out: Vector3 = (_player.global_position - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	var left := CLEAR - out.length()
	if left <= 0.0:
		_release()
		return
	var way: Vector3 = out.normalized() if out.length() > 0.05 else -actor.global_basis.z
	_player.move_and_collide(way * minf(left + 0.01, SHOVE_SPEED * delta))

func _release() -> void:
	if _player != null and is_instance_valid(_player):
		actor.remove_collision_exception_with(_player)
	_player = null

func exit() -> void:
	actor.pose.calm()
	actor.tongue.tucked = false
	if _spew != null:
		actor.stop_spew(_spew)
		_spew = null
	_release()
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
