extends State

const SHORTEST := 0.7

var _left := 0.0


func enter(_previous_state: State) -> void:
	_left = SHORTEST
	actor.hitbox.deactivate()
	actor.marker.vanish()
	actor.reel()


func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	if actor.get_player() == null or actor.player_gone():
		actor.give_up_chase()
		return
	_left -= delta
	if _left <= 0.0 and not actor.is_blown():
		state_machine.change_state(&"Chase")
