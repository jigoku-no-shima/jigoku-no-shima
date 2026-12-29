## Leap to juke the player. Crouches facing them while the landing spot beside them shows on
## the ground, sails over to it, and lands with a hit on anyone right under him.
## Then stands stunned for the leap's stun_after if it has one, or else goes straight into an
## attack from the new angle if the player is in reach.
extends State

var _elapsed: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _takeoff: float = 0.0
var _landed: bool = false
var _hit_active: bool = false
var _player_body: PhysicsBody3D

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_landed = false
	_hit_active = false
	actor.use_attack(actor.leap_attack)
	actor.start_leap_cooldown()
	_takeoff = actor.leap_takeoff_time()
	_from = actor.global_position
	_to = actor.leap_target()
	actor.velocity = Vector3.ZERO
	actor.play_anim(actor.attack_anim, 0.1, actor.current_pace)
	actor.marker.show_attack(actor.leap_attack, false, actor.attack_rate())
	actor.marker.global_position = _to

func physics_update(delta: float) -> void:
	_elapsed += delta
	var player: Node3D = actor.get_player()
	if player != null and _elapsed < actor.attack_hit_start:
		actor.face_toward(player.global_position)

	if _elapsed < _takeoff or _landed:
		actor.apply_gravity(delta)
		actor.stop_moving()
		actor.move_and_slide()
	elif _elapsed < actor.attack_hit_start:
		_fly(player)
	else:
		_land()

	if _landed and not _hit_active and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
		actor.play_strike()
		actor.on_strike(actor.current_attack)
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if _elapsed >= actor.attack_hit_end + actor.leap_recovery:
		_follow_up()

## Glides from the takeoff spot to the landing spot; the clip lifts his body off the ground
func _fly(player: Node3D) -> void:
	if _player_body == null and player is PhysicsBody3D:
		_player_body = player
		actor.add_collision_exception_with(_player_body)
	var air: float = maxf(actor.attack_hit_start - _takeoff, 0.01)
	var t: float = clampf((_elapsed - _takeoff) / air, 0.0, 1.0)
	var at: Vector3 = _from.lerp(_to, t)
	actor.velocity = Vector3.ZERO
	actor.global_position = Vector3(at.x, _from.y, at.z)

func _land() -> void:
	if _landed:
		return
	_landed = true
	actor.global_position = Vector3(_to.x, _from.y, _to.z)
	_restore_collision()
	actor.keep_player_out(get_physics_process_delta_time())

func can_break_off() -> bool:
	return _elapsed < _takeoff or (_landed and not _hit_active)

func _follow_up() -> void:
	if actor.current_attack.stun_after > 0.0:
		actor.stun_for(actor.current_attack.stun_after)
	elif actor.distance_to_player() <= actor.attack_range and actor.has_melee_attacks():
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	else:
		state_machine.change_state(&"Chase")

func _restore_collision() -> void:
	if _player_body != null and is_instance_valid(_player_body):
		actor.remove_collision_exception_with(_player_body)
	_player_body = null

func exit() -> void:
	_restore_collision()
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
