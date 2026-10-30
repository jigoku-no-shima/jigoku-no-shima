extends State

var _elapsed: float = 0.0
var _hit_active: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	actor.start_charge_cooldown()
	actor.play_anim(&"attackRun")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player != null:
		actor.move_toward_point(player.global_position, actor.charge_speed)
	actor.move_and_slide()
	_elapsed += delta

	if not _hit_active and _elapsed >= actor.charge_hit_start and _elapsed < actor.charge_hit_end:
		_hit_active = true
		actor.hitbox.activate()
	elif _hit_active and _elapsed >= actor.charge_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()

	if _elapsed >= actor.charge_duration:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.hitbox.deactivate()
