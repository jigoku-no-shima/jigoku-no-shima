## Plays the chosen melee attack with its danger marker on the ground.
## Picks its aim as it starts: where the player will be, as far as the attack's turn rate and turn time reach.
## The marker lies there from the first moment and only creeps after the player (CREEP) until the turn time,
## then lies still. The boss turns into it.
## Lunges straight along that aim during the wind-up,
## swings its hitbox during the hit window, and may chain straight into another attack,
## unless the attack leaves it stunned.
## A disc or half disc keeps following the step the boss really takes, shorter when the player is in the way
extends State

## Lunges stop this close to the player, in metres, so the boss doesn't push into them
const LUNGE_STOP := 1.0
const TURN_SHARE := 0.7
const SHORTEST_TURN := 0.18
const CREEP := 20.0

var _elapsed: float = 0.0
var _hit_active: bool = false
var _combo_checked: bool = false
var _combo: int = 0
var _attack: BossAttack
var _turn_until: float = 0.0
var _lunge_speed: float = 0.0
var _locked: bool = false
var _aim_yaw: float = 0.0
var _turn_from: float = 0.0
var _turn_at: float = 0.0
var _turn_long: float = 0.0
var _creeps_until: float = 0.0
var _beside: float = 0.0

func enter(_previous_state: State) -> void:
	_combo = 0
	_start(false)

func _start(chained: bool) -> void:
	_elapsed = 0.0
	_hit_active = false
	_combo_checked = false
	_locked = false
	_attack = actor.current_attack
	var pace: float = actor.current_pace
	_turn_until = 0.0 if actor.aims_ahead else _attack.turn_time() / pace
	_lunge_speed = _attack.lunge / actor.attack_hit_start if actor.attack_hit_start > 0.0 else 0.0
	if chained:
		actor.restart_anim(actor.attack_anim, pace, actor.combo_blend)
	else:
		actor.play_anim(actor.attack_anim, 0.1, pace)
	_aim_once(_turn_until + (actor.attack_hit_start - _turn_until) * actor.attack_lead, _turn_until, _attack.turn_rate, deg_to_rad(_attack.beside))
	actor.marker.show_attack(_attack, true, actor.attack_rate())
	_lay_mark()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if _elapsed < actor.attack_hit_end:
		_creep(_turn_until + maxf(actor.attack_hit_start - _turn_until, 0.0) * actor.attack_lead - _elapsed, delta)
		_turn_to_mark()
	_lunge(player)
	actor.move_and_slide()
	_elapsed += delta
	if _attack.area != BossAttack.Area.STRIP and _elapsed < actor.attack_hit_end:
		actor.marker.global_position = actor.global_position
		actor.marker.set_step(_step_left())

	if not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
		actor.play_strike()
		actor.on_strike(_attack)
		if _attack.lies_ahead > 0.0:
			actor.shift_hurtbox(_attack.lies_ahead)
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if not _combo_checked and _elapsed >= actor.attack_hit_end and actor.combo_turn_rate > 0.0 and player != null:
		actor.turn_toward(player.global_position, actor.combo_turn_rate, delta)
	if not _combo_checked and _elapsed >= actor.attack_hit_end + actor.combo_delay:
		_combo_checked = true
		if _attack.stun_after <= 0.0 and actor.wants_combo(_combo) and actor.has_melee_attacks():
			actor.choose_combo_attack()
			_combo += 1
			actor.hitbox.deactivate()
			_start(true)
			return

	if actor.wants_shift() and _elapsed >= actor.attack_duration:
		state_machine.change_state(&"Chase")
	elif _attack.stun_after > 0.0 and _elapsed >= actor.attack_duration:
		actor.stun_for(_attack.stun_after)
	elif _elapsed >= actor.attack_duration + actor.recovery_time():
		state_machine.change_state(&"Chase")

func can_break_off() -> bool:
	return actor.may_break_off(_elapsed)

func _aim_once(ahead: float, turns_for: float, rate: float, beside: float = 0.0) -> void:
	_locked = false
	_creeps_until = _elapsed + turns_for
	_beside = beside
	_turn_from = actor.rotation.y
	_turn_at = _elapsed
	_aim_yaw = _turn_from
	if turns_for > 0.0:
		var most := deg_to_rad(rate) * turns_for
		_aim_yaw += clampf(angle_difference(_turn_from, _wanted_yaw(ahead)), -most, most)
	_turn_long = clampf(absf(_aim_yaw - _turn_from) / maxf(deg_to_rad(rate) * TURN_SHARE, 0.01), minf(SHORTEST_TURN, turns_for), turns_for)

func _wanted_yaw(ahead: float) -> float:
	var toward: Vector3 = (actor.player_in(maxf(ahead, 0.0)) - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	return atan2(-toward.x, -toward.z) - _beside if toward.length_squared() > 0.01 else _aim_yaw

func _creep(ahead: float, delta: float) -> void:
	if _elapsed >= _creeps_until:
		return
	_aim_yaw = rotate_toward(_aim_yaw, _wanted_yaw(ahead), deg_to_rad(CREEP) * delta)
	actor.marker.global_rotation.y = _aim_yaw + _beside

func _lay_mark() -> void:
	actor.marker.pin(_step_left())
	actor.marker.global_rotation.y = _aim_yaw + _beside

func _turn_to_mark() -> void:
	var left := _turn_at + _turn_long - _elapsed
	_locked = left <= 0.0 and _elapsed >= _creeps_until
	actor.rotation.y = lerp_angle(_turn_from, _aim_yaw, 1.0 if left <= 0.0 else smoothstep(0.0, 1.0, 1.0 - left / _turn_long))

func _way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _aim_yaw + _beside)

func aim_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _aim_yaw + _beside), actor.global_position)

func _step_left() -> float:
	var left: float = _lunge_speed * maxf(actor.attack_hit_start - _elapsed, 0.0)
	var player: Node3D = actor.get_player()
	if _attack.area == BossAttack.Area.STRIP or player == null:
		return left
	var forward := _way()
	var toward: Vector3 = (player.global_position - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	if toward.length() <= LUNGE_STOP:
		return 0.0
	var aside := absf(toward.cross(forward).y)
	if toward.dot(forward) <= 0.0 or aside >= LUNGE_STOP:
		return left
	return minf(left, toward.dot(forward) - sqrt(LUNGE_STOP * LUNGE_STOP - aside * aside))

## Steps forward during the wind-up, so backing away isn't enough to dodge
func _lunge(player: Node3D) -> void:
	var forward := _way()
	var stepping: bool = _lunge_speed > 0.0 and _elapsed < actor.attack_hit_start and player != null
	if stepping and actor.horizontal_distance_to(player.global_position) > LUNGE_STOP and actor.can_step_toward(forward):
		actor.velocity.x = forward.x * _lunge_speed
		actor.velocity.z = forward.z * _lunge_speed
	else:
		actor.stop_moving()

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.shift_hurtbox(0.0)
