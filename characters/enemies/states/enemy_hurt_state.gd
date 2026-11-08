extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.hurt_duration
	var player: Node3D = actor.get_player()
	if player != null:
		var away: Vector3 = actor.global_position - player.global_position
		away.y = 0.0
		away = away.normalized()
		actor.velocity.x = away.x * actor.knockback_force
		actor.velocity.z = away.z * actor.knockback_force
	if actor.is_on_floor():
		actor.velocity.y = actor.knockback_lift
	actor.play_anim(&"hurt")
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var keep := exp(-actor.knockback_friction * delta)
	actor.velocity.x *= keep
	actor.velocity.z *= keep
	if actor.leads_into_safe_zone(Vector3(actor.velocity.x, 0.0, actor.velocity.z).normalized()):
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	actor.move_and_slide()
	_time_left -= delta
	
	if _time_left <= 0.0:
		state_machine.change_state(&"Chase")
