## Plays the chosen attack. Faces the player once as the wind-up starts and holds that aim,
## then swings its hitbox (scratch, upper punch, lunge), slams the ground once (stomp)
## or lands the strikes it marked on the ground
extends State

var _elapsed: float = 0.0
var _hit_active: bool = false
var _stomped: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	_stomped = false
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	var player: Node3D = actor.get_player()
	if player != null:
		var toward: Vector3 = player.global_position - actor.global_position
		toward.y = 0.0
		if toward.length_squared() > 0.001:
			actor.rotation.y = atan2(-toward.x, -toward.z)
	actor.play_anim(actor.clip(), 0.15, actor.warning_pace())
	actor.begin_attack()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	if actor.attack_anim == actor.LUNGE and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		var ahead: Vector3 = -actor.global_basis.z * actor.lunge_reach / (actor.attack_hit_end - actor.attack_hit_start)
		actor.velocity.x = ahead.x
		actor.velocity.z = ahead.z
	else:
		actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	actor.turn_for_next(_elapsed, delta)
	actor.update_strikes(_elapsed)

	if actor.is_stomping():
		if not _stomped and _elapsed >= actor.stomp_time():
			_stomped = true
			actor.stomp()
			actor.burst_roots()
	elif not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
		actor.play_strike()
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if _elapsed >= actor.attack_duration:
		actor.resting = actor.rest_time()
		state_machine.change_state(&"Chase")

func can_break_off() -> bool:
	if _hit_active or actor.is_landing(_elapsed, actor.LAST_MOMENT):
		return false
	var hit: float = actor.stomp_time() if actor.is_stomping() else actor.attack_hit_start
	return _elapsed < hit - actor.LAST_MOMENT or _elapsed >= hit

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.clear_strikes()
	actor.heart_open = false
