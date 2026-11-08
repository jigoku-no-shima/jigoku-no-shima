extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	actor.play_anim(actor.death_anim)
	_time_left = actor.death_pop_delay
	actor.hurtbox.set_deferred("monitorable", false)
	actor.hitbox.deactivate()
	actor.play_death_sounds()
	print("%s died" % actor.name)
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_time_left -= delta
	
	if _time_left <= 0.0:
		DeathBurst.spawn(actor.get_parent(), actor.global_position + Vector3.UP)
		actor.queue_free()
