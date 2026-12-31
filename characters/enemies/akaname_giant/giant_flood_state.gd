extends State

const LENGTH := 2.7
const GULP := 0.85
const GAP := 0.3
const TURN_RATE := 540.0

var _elapsed: float = 0.0
var _spots: Array[Vector3] = []
var _pours := false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_pours = false
	actor.begin_flood()
	_spots = actor.flood_spots()
	actor.play_anim(&"idle", 0.2)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.turn_toward(actor.spew_aim(_spots[0]), TURN_RATE, delta)
	actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	actor.tongue.tucked = true
	actor.pose.gulp = smoothstep(0.0, GULP * 0.8, _elapsed) if not _pours else lerpf(actor.pose.gulp, 0.0, 0.4)
	if not _pours and _elapsed >= GULP:
		_pours = true
		actor.start_spew(_spots, GAP)
	if _pours:
		actor.pose.jerk = lerpf(actor.pose.jerk, 1.0, 0.3)
	if _elapsed >= LENGTH:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.stop_spew()
	actor.pose.calm()
	actor.tongue.tucked = false
