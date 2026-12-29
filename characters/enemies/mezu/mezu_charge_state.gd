## The shared charge. When it ends he digs his hooves in and slides to a stop
extends "res://characters/enemies/boss/arena_charge_state.gd"

const SLIDE := 0.5

func _end_run() -> void:
	var ran := _running
	super._end_run()
	if not ran:
		return
	actor.play_anim(&"skid", 0.08)
	if actor.can_step_toward(_direction):
		actor.velocity.x = _direction.x * actor.charge_speed * SLIDE
		actor.velocity.z = _direction.z * actor.charge_speed * SLIDE
