extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.hurt_duration
	var away: Vector3 = actor.global_position - actor.hurtbox.last_hit_from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = actor.armature.global_basis.z
		away.y = 0.0
	away = away.normalized()
	actor.velocity.x = away.x * actor.knockback_force
	actor.velocity.z = away.z * actor.knockback_force
	if actor.is_on_floor():
		actor.velocity.y = actor.knockback_lift

func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var keep := exp(-actor.knockback_friction * delta)
	actor.velocity.x *= keep
	actor.velocity.z *= keep
	actor.move_and_slide()
	_time_left -= delta

	if _time_left <= 0.0:
		state_machine.change_state(&"Idle")
