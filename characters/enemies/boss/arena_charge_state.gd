## Braced charge. Faces a little ahead of where the player is heading and shows the lane on the
## ground, braces (shorter when enraged), then runs straight down the lane
## with its hitbox on until hit_end, stopping early at a wall, a drop, or a little past the player.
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

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	_running = false
	_attack = actor.charge_attack
	_brace = actor.charge_brace_time()
	_run_end = _brace + actor.charge_run_time()
	actor.use_attack(_attack)
	actor.hitbox.unblockable = false
	_start = actor.global_position
	actor.start_charge_cooldown()
	_direction = -actor.global_basis.z
	var toward: Vector3 = actor.charge_aim() - actor.global_position
	toward.y = 0.0
	if toward.length_squared() > 0.001:
		_direction = toward.normalized()
	# Turns at once, so the lane shown is the lane it runs
	actor.rotation.y = atan2(-_direction.x, -_direction.z)
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.restart_anim(&"attackRun", 0.0)
	actor.marker.show_strip(_attack.width, 0.0, actor.charge_lane_length(), _brace, _run_end, false)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	if _elapsed >= _brace and _elapsed < _run_end:
		if not _running:
			_running = true
			actor.restart_anim(&"attackRun", actor.charge_anim_speed)
		if actor.charge_passed_player(_direction):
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
	actor.hitbox.unblockable = actor.horizontal_distance_to(_start) > actor.charge_parry_distance()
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

## Stops the run where it is and goes straight to recovering
func _end_run() -> void:
	if _elapsed < _run_end:
		_run_end = _elapsed
		actor.marker.hide_marker()
	if _running:
		_running = false
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		actor.play_anim(&"idle")

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
