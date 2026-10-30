extends State

var _time_left: float = 0.0

func enter(_previous_state: State) -> void:
	_time_left = actor.retreat_duration
	actor.play_anim(&"ruAway")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player != null:
		var away: Vector3 = actor.global_position - player.global_position
		away.y = 0.0
		actor.move_toward_point(actor.global_position + away.normalized() * 2.0, actor.retreat_speed)
	actor.move_and_slide()
	_time_left -= delta

	if _time_left <= 0.0:
		state_machine.change_state(&"Chase")
