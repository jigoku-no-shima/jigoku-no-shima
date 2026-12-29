extends State

var _elapsed: float = 0.0
var _hit_active: bool = false
var _landed: bool = false
var _leaped: bool = false
var _attack: EnemyAttack

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	_landed = false
	_leaped = false
	_attack = actor.current_attack
	if not actor.hitbox.hit_landed.is_connected(_on_hit_landed):
		actor.hitbox.hit_landed.connect(_on_hit_landed)
	actor.play_anim(_attack.anim, 0.12, _attack.warning_pace())
	actor.play_attack_sound(_attack.warn_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	if _elapsed < _attack.when(_attack.turn_time()):
		actor.turn_toward(actor.aim_point(actor.attack_hit_start - _elapsed), _attack.turn_rate, delta)
	actor.set_warning(minf(_elapsed / actor.attack_hit_start, 1.0) if _elapsed < actor.attack_hit_end else 0.0)
	_leap()
	actor.move_and_slide()
	_elapsed += delta

	if not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.play_anim(_attack.anim, 0.0, _attack.speed)
		actor.play_attack_sound(_attack.strike_sound)
		if _attack.uses_tongue:
			actor.tongue.active = true
		actor.hitbox.activate()
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		_rest()
		actor.end_turn()
	var ends: float = _attack.when(_attack.landed_duration) if _landed and _attack.landed_duration > 0.0 else actor.attack_duration
	if _elapsed >= ends:
		state_machine.change_state(&"Chase")

func exit() -> void:
	_rest()
	if _elapsed < actor.attack_hit_end:
		actor.stop_attack_sound()
	actor.busy = false

func _rest() -> void:
	actor.set_warning(0.0)
	actor.hitbox.deactivate()
	if actor.tongue != null:
		actor.tongue.active = false

func _leap() -> void:
	var at := _attack.clip_time(_elapsed)
	var leaping := _attack.leap > 0.0 and at >= _attack.leap_start and at < _attack.leap_end
	if leaping and _can_leap():
		var pace := _attack.warning_pace() if _elapsed < _attack.warning else _attack.speed
		var step: Vector3 = -actor.global_basis.z * _attack.leap / (_attack.leap_end - _attack.leap_start) * pace
		actor.velocity.x = step.x
		actor.velocity.z = step.z
		if not _leaped:
			actor.velocity.y += _attack.leap_lift
		_leaped = true
	elif _leaped:
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	else:
		actor.stop_moving()

func _can_leap() -> bool:
	var target: Node3D = actor.get_target()
	return target != null and actor.horizontal_distance_to(target.global_position) > _attack.leap_stop and actor.can_step_toward(-actor.global_basis.z)

func _on_hit_landed(_direction: Vector3, _killed: bool) -> void:
	_landed = true
