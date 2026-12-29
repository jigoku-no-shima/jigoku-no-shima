extends State

const FLEE_SECONDS := 2.5

var _flee_left: float = 0.0

func enter(_previous_state: State) -> void:
	_flee_left = FLEE_SECONDS

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Idle")
		return
	if actor.player_calms_enemies():
		actor.give_up_chase()
		return
	var distance: float = actor.distance_to_player()
	if distance > actor.aggro_range or actor.is_player_safe() or actor.is_far_from_home():
		actor.give_up_chase()
		return
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED)
	var sees: bool = actor.can_see_player()
	var fleeing: bool = sees and distance < actor.keep_min and _flee_left > 0.0 and actor.find_retreat(player.global_position)
	if fleeing:
		_flee_left -= delta
		actor.walk_toward(actor.retreat_spot, speed)
	elif distance > actor.keep_max or not sees:
		actor.walk_toward(player.global_position, speed)
	else:
		actor.stop_moving()
		actor.face_toward(player.global_position)
	actor.move_and_slide()
	if sees and not fleeing and distance <= actor.keep_max:
		state_machine.change_state(&"Attack")
