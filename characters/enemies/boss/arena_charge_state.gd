## Braced charge. Shows the lane on the ground, cut short before anything in the way, and keeps
## turning it a step ahead of the player during the brace (shorter when enraged).
## Then the lane locks in time for the player to step out of it, and the boss runs straight
## down it with its hitbox on until hit_end, stopping early at the lane's end, a drop, or a
## little past the player once it is where it meant to meet them.
## Running into a wall anyway stuns it for charge_wall_stun.
## It can be blocked or parried only within charge_parry_reach of its start; past that it is unblockable
extends State

var _elapsed: float = 0.0
var _hit_active: bool = false
var _running: bool = false
var _direction: Vector3 = Vector3.FORWARD
var _attack: BossAttack
var _run_end: float = 0.0
var _brace: float = 0.0
var _start: Vector3 = Vector3.ZERO
var _travel: float = 0.0
var _shown: float = 0.0
var _meet: float = 0.0
var _turn_until: float = 0.0
var _locked: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	_running = false
	_locked = false
	_attack = actor.charge_attack
	_brace = actor.charge_brace_time()
	_turn_until = actor.charge_turn_time()
	actor.use_attack(_attack)
	actor.hitbox.unblockable = false
	_start = actor.global_position
	actor.start_charge_cooldown()
	_measure_lane()
	_shown = _travel
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.restart_anim(&"attackRun", 0.0)
	actor.marker.show_strip(_attack.width, 0.0, actor.charge_lane_length(_travel), _brace, _brace + actor.charge_run_time())

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	if not _locked:
		_aim_lane(delta)
	if _elapsed >= _brace and _elapsed < _run_end:
		if not _running:
			_running = true
			actor.restart_anim(&"attackRun", actor.charge_anim_speed)
		if actor.horizontal_distance_to(_start) >= _meet and actor.charge_passed_player(_direction):
			_end_run()
		elif actor.can_step_toward(_direction):
			actor.velocity.x = _direction.x * actor.charge_speed
			actor.velocity.z = _direction.z * actor.charge_speed
		else:
			_end_run()
	else:
		if _running:
			_end_run()
		actor.stop_moving()
	actor.move_and_slide()
	# Parryable only close to where the charge started
	actor.hitbox.unblockable = actor.horizontal_distance_to(_start) > actor.charge_parry_distance(_travel)
	if _running and actor.charge_hit_wall():
		_end_run()
		actor.stun_for(actor.charge_wall_stun)
		return
	if _running and actor.is_on_wall():
		_end_run()
	_elapsed += delta

	if not _hit_active and _running and _elapsed >= _brace and _elapsed < _run_end:
		_hit_active = true
		actor.hitbox.activate()
	elif _hit_active and _elapsed >= _run_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if _elapsed >= _run_end + actor.charge_recovery:
		state_machine.change_state(&"Chase")

func _aim_lane(delta: float) -> void:
	var aim: Vector3 = actor.charge_aim(_brace - _elapsed)
	_meet = actor.horizontal_distance_to(aim)
	if _elapsed >= _turn_until or actor.charge_must_lock(_brace - _elapsed):
		_locked = true
		actor.marker.pin(_travel - _shown)
		return
	actor.turn_toward(aim, _attack.turn_rate, delta)
	_measure_lane()
	actor.marker.set_step(_travel - _shown)

func _measure_lane() -> void:
	_direction = -actor.global_basis.z
	_travel = actor.charge_clear_travel(_direction)
	_run_end = _brace + minf(actor.charge_run_time(), _travel / actor.charge_speed)

## Stops the run where it is and goes straight to recovering
func _end_run() -> void:
	_run_end = minf(_run_end, _elapsed)
	actor.marker.hide_marker()
	if _running:
		_running = false
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		actor.play_anim(&"idle")

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
