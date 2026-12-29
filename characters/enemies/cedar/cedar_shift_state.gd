extends State

const WITHER_TIME := 3.5
const THORNS_WARN := 2.65
const ARMS_OUT := 2.7
const TEAR_TIME := 3.9
const TEAR_AT := 2.4

var _elapsed: float = 0.0
var _turned: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_turned = false
	actor.phase += 1
	actor._fresh_phase = true
	actor.hurtbox.ignores_hits = true
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	if actor.phase == 2:
		actor.play_anim(&"wither", 0.2)
		actor.shed_leaves()
		actor.grow_thorns(THORNS_WARN)
	else:
		actor.play_anim(&"tear", 0.2)
		actor.play_sound(actor.strain_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	actor.turn_toward(player.global_position, 60.0, delta)
	actor.move_and_slide()
	_elapsed += delta
	if not _turned and _elapsed >= (ARMS_OUT if actor.phase == 2 else TEAR_AT):
		_turned = true
		if actor.phase == 2:
			actor.throw_arms_out()
		else:
			actor.bare_heart()
	if _elapsed >= (WITHER_TIME if actor.phase == 2 else TEAR_TIME):
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.hurtbox.ignores_hits = false
