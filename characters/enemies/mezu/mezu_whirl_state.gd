## Winds up, then turns twice with the chains of both cuffs flying round him. Everything they reach
## is hit once, from his body to their ends. Then he stumbles and stands open
extends State

const PACE := 1.0
const HIT_FROM := 1.75
const HIT_UNTIL := 2.6
const END := 4.2
const STUMBLES: Array[float] = [2.92, 3.2]
const HEIGHT := 1.6

var _elapsed: float = 0.0
var _struck: bool = false
var _swung: int = 0
var _stumbled: int = 0

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_struck = false
	_swung = 0
	_stumbled = 0
	actor.rest_special(&"Whirl")
	actor.play_anim(&"whirl", 0.15, PACE)
	actor.ring.show_ring(actor.whirl_inner, actor.whirl_outer, HIT_FROM, HIT_UNTIL)
	actor.play_sound(actor.chain_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	if actor.get_player() == null or actor.player_gone():
		actor.give_up_chase()
		return
	_elapsed += delta
	actor.look.whirl_chains(_elapsed, HIT_FROM, HIT_UNTIL, actor.whirl_outer)
	if _swung < 2 and _elapsed >= HIT_FROM + 0.42 * _swung:
		_swung += 1
		actor.burst_ground(actor.global_position, actor.whirl_outer - 0.4, actor.whirl_outer - 1.2, 0.5, actor.sweep_sound)
	if _stumbled < STUMBLES.size() and _elapsed >= STUMBLES[_stumbled]:
		actor.burst_ground(actor.global_position + actor.global_basis.x * (0.35 if _stumbled == 1 else -0.35), 0.5, 0.0, 0.8, actor.skid_sound if _stumbled == 0 else actor.hoof_sound)
		_stumbled += 1
	if not _struck and _elapsed >= HIT_FROM and _elapsed <= HIT_UNTIL:
		_strike()
	if _elapsed >= END:
		state_machine.change_state(&"Chase")

func _strike() -> void:
	var player := actor.get_player() as Player
	if player == null or not player.is_alive() or actor.player_calms_enemies() or not threatens(player.global_position, 0.0):
		return
	_struck = true
	player.hurtbox.take_hit(actor.whirl_damage, actor.global_position, true)

func threatens(point: Vector3, slack: float) -> bool:
	var away: float = actor.horizontal_distance_to(point)
	return _elapsed <= HIT_UNTIL and absf(point.y - actor.global_position.y) < HEIGHT and away <= actor.whirl_outer + slack

func can_break_off() -> bool:
	return _elapsed < HIT_FROM or _elapsed > HIT_UNTIL

func exit() -> void:
	actor.ring.hide_marker()
	actor.look.pull_chains_in()
