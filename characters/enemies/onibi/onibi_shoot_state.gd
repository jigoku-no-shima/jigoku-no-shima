extends State

var _elapsed := 0.0
var _shot := false
var _side := 1.0

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_shot = false
	_side = 1.0 if randf() < 0.5 else -1.0
	actor.busy = true
	actor.pick_shot()
	actor.play_attack_sound(actor.warn_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null:
		actor.stop_moving()
	else:
		if _shot:
			actor.try_dodge()
		if actor.is_dodging() and _shot:
			actor.dodge()
		elif not actor.strafe(player.global_position, _side, actor.aim_drift, actor.horizontal_distance_to(player.global_position)):
			_side = -_side
	actor.move_and_slide()
	_elapsed += delta
	if not _shot:
		actor.set_windup(_elapsed / actor.attack_hit_start)
		if _elapsed >= actor.attack_hit_start - actor.aim_lock and not actor.has_aim():
			actor.lock_aim()
		if _elapsed >= actor.attack_hit_start:
			_shot = true
			actor.set_windup(0.0)
			actor.shoot()
			actor.reload_left = actor.attack_duration - _elapsed + actor.attack_cooldown
			actor.end_turn()
	if _elapsed >= actor.attack_duration:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.set_windup(0.0)
	if not _shot:
		actor.stop_attack_sound()
	actor.busy = false
