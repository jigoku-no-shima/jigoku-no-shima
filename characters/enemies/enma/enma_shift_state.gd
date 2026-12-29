extends State

const RISE_TIME := 3.4
const ARM_AT := 0.72
const OTHER_ARM_AT := 0.9
const PUSH_AT := 1.3
const DESK_AT := 2.35
const IGNITE_TIME := 3.4
const DRIVE_AT := 1.3
const FIRE_WARNING := 2.2

var _elapsed: float = 0.0
var _cues: Array[Array] = []

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	actor.hurtbox.ignores_hits = true
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.enter_phase(actor.phase + 1)
	if actor.phase == 2:
		_cues = [[0.12, actor.play_sound.bind(actor.rise_sound)], [ARM_AT, actor.burst_arm.bind("seat_arm_l")], [OTHER_ARM_AT, actor.burst_arm.bind("seat_arm_r")], [PUSH_AT, actor.push_seat_back], [DESK_AT, actor.break_desk]]
		actor.play_anim(&"stand_up", 0.2)
	else:
		_cues = [[0.0, actor.warn_of_fire.bind(FIRE_WARNING)], [DRIVE_AT, actor.drive_stamp]]
		actor.play_anim(&"ignite", 0.2)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	actor.stop_moving()
	if actor.phase == 3:
		actor.turn_toward(player.global_position, 70.0, delta)
	actor.move_and_slide()
	_elapsed += delta
	for cue in _cues.duplicate():
		if _elapsed >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	if _elapsed >= (RISE_TIME if actor.phase == 2 else IGNITE_TIME):
		state_machine.change_state(&"Chase")

func exit() -> void:
	_cues.clear()
	actor.hurtbox.ignores_hits = false
