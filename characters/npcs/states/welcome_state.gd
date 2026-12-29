class_name WelcomeState
extends State

const MEET := 2.2
const LONGEST := 25.0
const ENDS := 4.6
const TURNS_AT := 2.0
const BOWS_AT := 2.9

var guest: EscortNPC
## Stays with the guest until it is let go
var stays := false

var _time := 0.0
var _met := -1.0

func enter(_previous_state: State) -> void:
	_time = 0.0
	_met = -1.0

func exit() -> void:
	stays = false

## To just before the bow, turned to the hero
func bow_in(seconds: float) -> void:
	_met = BOWS_AT - seconds
	actor.rotation.y = actor.yaw_to(actor.get_player().global_position)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_time += delta
	if not is_instance_valid(guest) or _time > LONGEST or (_met > ENDS and not stays):
		state_machine.change_state(&"Return")
		return
	if _met < TURNS_AT:
		actor.turn_to(actor.yaw_to(guest.global_position), NPC.TALK_SLACK, 0.0)
	else:
		actor.look_at_player()
	if _met < 0.0:
		if actor.horizontal_distance_to(guest.global_position) < MEET or not guest.coming_home:
			_met = 0.0
		return
	for moment: Array in [[0.5, &"happy"], [BOWS_AT, &"bow"]]:
		if _met < (moment[0] as float) and _met + delta >= (moment[0] as float):
			actor.gestures._queue.append({"move": moment[1], "at": actor.gestures._clock})
	_met += delta
