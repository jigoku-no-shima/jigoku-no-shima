extends State

const RETARGET_EVERY := 0.4

var _retarget_wait: float = 0.0

func enter(_previous_state: State) -> void:
	_retarget_wait = RETARGET_EVERY
	actor.play_anim(&"run", 0.15, actor.run_anim_speed)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)

	_retarget_wait -= delta
	if _retarget_wait <= 0.0:
		_retarget_wait = RETARGET_EVERY
		actor.update_target()

	var target: Node3D = actor.get_target()
	if target == null:
		actor.give_up_chase()
		return

	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED)
	actor.move_toward_point(target.global_position, speed)
	actor.move_and_slide()

	var distance: float = actor.distance_to_target()
	if distance <= actor.attack_range and not actor.is_target_safe():
		state_machine.change_state(&"Attack")
	elif distance > actor.aggro_range or actor.is_target_safe() or actor.is_far_from_home():
		actor.give_up_chase()
