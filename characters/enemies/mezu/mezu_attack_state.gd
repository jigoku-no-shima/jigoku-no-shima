## The shared attack, with the chain that flies out of his cuff in the lash
extends "res://characters/enemies/boss/arena_attack_state.gd"

func physics_update(delta: float) -> void:
	super.physics_update(delta)
	if actor.phase == 3 and _attack.anim == &"lash" and state_machine.current_state == self:
		actor.look.lash_chain(_elapsed, actor.attack_hit_start, actor.attack_hit_end, _attack.near_edge + _attack.length)

func exit() -> void:
	super.exit()
	actor.look.pull_chains_in()

func threatens(point: Vector3, slack: float) -> bool:
	if _elapsed > actor.attack_hit_end:
		return false
	var local: Vector3 = aim_frame().affine_inverse() * point
	if _attack.area == BossAttack.Area.STRIP:
		return absf(local.x) < _attack.width / 2.0 + slack and -local.z > _attack.near_edge - slack and -local.z < _attack.near_edge + _attack.length + _step_left() + slack
	return Vector2(local.x, local.z + _step_left()).length() < _attack.radius + slack and (_attack.area == BossAttack.Area.CIRCLE or local.z < slack)
