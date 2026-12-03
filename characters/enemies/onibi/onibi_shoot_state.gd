extends State

var _elapsed := 0.0
var _shot := false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_shot = false

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	var player: Node3D = actor.get_player()
	if player != null:
		actor.face_toward(player.global_position)
	actor.move_and_slide()
	_elapsed += delta
	if not _shot:
		actor.set_windup(_elapsed / actor.attack_hit_start)
		if _elapsed >= actor.attack_hit_start:
			_shot = true
			actor.set_windup(0.0)
			actor.shoot()
	if _elapsed >= actor.attack_duration + actor.attack_cooldown:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.set_windup(0.0)
