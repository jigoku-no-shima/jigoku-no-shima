## Plays the chosen attack. Faces the player once as the wind-up starts and holds that aim,
## then swings its hitbox (scratch, upper punch) or slams the ground once (stomp)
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
	actor.play_anim(actor.attack_anim, 0.15, actor.attack_speed)
	actor.show_attack_marker()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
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
