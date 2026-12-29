extends State

const BITE_AT := 0.83
const DURATION := 1.54
const TURN_RATE := 200.0
const STRUGGLE_SECONDS := 0.4

@export var bite_damage: float = 14.0

var _elapsed: float = 0.0
var _struggle: float = 0.0
var _bitten: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_struggle = 0.0
	_bitten = false
	actor.busy = true
	actor.play_anim(&"gnaw", 0.08)
	actor.play_attack_sound(actor.hold_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	if not _bitten:
		_hold(actor.get_player() as Player, delta)
	elif _elapsed >= DURATION:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.set_warning(0.0)
	actor.busy = false

func _hold(player: Player, delta: float) -> void:
	if not actor.can_hold(player):
		state_machine.change_state(&"Chase")
		return
	actor.turn_toward(player.global_position, TURN_RATE, delta)
	actor.set_warning(minf(_elapsed / BITE_AT, 1.0))
	if player.get_move_direction().dot(actor.global_basis.z) < 0.5 and player.get_move_direction() != Vector3.ZERO:
		_struggle += delta
	if _struggle >= STRUGGLE_SECONDS:
		state_machine.change_state(&"Hurt")
	elif _elapsed >= BITE_AT:
		_bitten = true
		actor.play_attack_sound(actor.gnaw_sound)
		actor.set_warning(0.0)
		actor.end_turn()
		if player.hurtbox.take_hit(bite_damage, actor.global_position):
			state_machine.change_state(&"Stunned")
