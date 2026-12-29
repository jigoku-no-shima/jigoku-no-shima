## Plays the chosen melee attack with its danger marker on the ground.
## Turns toward the player (ahead of them by the boss's attack_lead) at the attack's turn rate
## until its turn time (at once when it already aims ahead), then locks its aim and leaves the marker on the ground. Lunges straight ahead during the wind-up,
## swings its hitbox during the hit window, and may chain straight into another attack,
## unless the attack leaves it stunned
extends State

## Lunges stop this close to the player, in metres, so the boss doesn't push into them
const LUNGE_STOP := 1.0

var _elapsed: float = 0.0
var _hit_active: bool = false
var _combo_checked: bool = false
var _combo: int = 0
var _attack: BossAttack
var _turn_until: float = 0.0
var _lunge_speed: float = 0.0
var _locked: bool = false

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
	actor.marker.show_attack(_attack, true, actor.attack_rate())
	actor.marker.set_step(_step_left())

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if not _locked and _elapsed >= _turn_until:
		_lock()
	elif not _locked:
		actor.marker.set_step(_step_left())
		if player != null:
			actor.turn_toward(actor.player_in((actor.attack_hit_start - _elapsed) * actor.attack_lead), _attack.turn_rate, delta)
	_lunge(player)
	actor.move_and_slide()
	_elapsed += delta

	if not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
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

	if _attack.stun_after > 0.0 and _elapsed >= actor.attack_duration:
		actor.stun_for(_attack.stun_after)
	elif _elapsed >= actor.attack_duration + actor.recovery_time():
		state_machine.change_state(&"Chase")

func _lock() -> void:
	_locked = true
	actor.marker.pin(_step_left())

func _step_left() -> float:
	return _lunge_speed * maxf(actor.attack_hit_start - _elapsed, 0.0)

## Steps forward during the wind-up, so backing away isn't enough to dodge
func _lunge(player: Node3D) -> void:
	var forward: Vector3 = -actor.global_basis.z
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
