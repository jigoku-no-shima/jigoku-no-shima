extends State

const GLAD := 4.0
const STROLL := 1.6
const LONGEST := 40.0

var _time := 0.0
var _arrived := false

func enter(_previous_state: State) -> void:
	_time = 0.0
	_arrived = false

## To just before the bow, turned to the hero
func bow_in(seconds: float) -> void:
	_arrived = true
	actor.coming_home = false
	_time = EscortNPC.BOWS_AT - seconds
	actor.rotation.y = actor.yaw_to(actor.get_player().global_position)

func physics_update(delta: float) -> void:
	if actor.update_hop(delta):
		return
	actor.apply_gravity(delta)
	_time += delta
	var left: float = actor.way_to(actor.home_position)
	if _arrived:
		actor.slow_down(delta)
		actor.be_glad(_time)
		if _time > GLAD:
			state_machine.change_state(&"Idle")
	elif actor.horizontal_distance_to(actor.home_position) < 0.25:
		_time = 0.0
		if not actor.coming_home:
			state_machine.change_state(&"Idle")
			return
		_arrived = true
		actor.coming_home = false
	else:
		if (left > 30.0 or _time > LONGEST) and not actor.is_seen(actor.global_position) and not actor.is_seen(actor.home_position):
			actor.place_at(actor.home_position)
		var speed: float = actor.homecoming_speed if actor.coming_home else STROLL
		actor.go_along(minf(speed, sqrt(2.0 * EscortNPC.BRAKE * left) + 0.25), delta)
	actor.move_and_slide()
