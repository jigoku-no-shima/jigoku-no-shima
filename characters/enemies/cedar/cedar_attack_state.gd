## Plays the chosen attack. Turns toward the player during the wind-up,
## then swings its hitbox (scratch, upper punch) or slams the ground once (stomp)
extends State

var _elapsed: float = 0.0
var _hit_active: bool = false
var _stomped: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	_stomped = false
	actor.play_anim(actor.attack_anim, 0.15, actor.attack_speed)
	actor.show_attack_marker()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	var player: Node3D = actor.get_player()
	var strike_at: float = actor.stomp_time() if actor.is_stomping() else actor.attack_hit_start
	if player != null and _elapsed < strike_at:
		actor.face_toward(player.global_position)
	actor.move_and_slide()
	_elapsed += delta

	if actor.is_stomping():
		if not _stomped and _elapsed >= actor.stomp_time():
			_stomped = true
			actor.stomp()
			actor.burst_roots()
	elif not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if _elapsed >= actor.attack_duration + actor.attack_cooldown:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
