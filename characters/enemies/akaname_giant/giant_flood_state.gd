extends State

const LENGTH := 2.4
const GULP := 0.35
const RUN_FROM := 0.85

var _elapsed: float = 0.0
var _spots: Array[Vector3] = []
var _next: int = 0
var _spew: Node3D

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_next = 0
	actor.begin_flood()
	_spots = actor.flood_spots()
	actor.play_anim(&"idle", 0.2)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	var lip: Vector3 = actor.mouth()
	actor.tongue.tucked = true
	actor.pose.gulp = smoothstep(0.0, GULP * 0.8, _elapsed) if _spew == null else lerpf(actor.pose.gulp, 0.0, 0.4)
	if _spew == null and _elapsed >= GULP:
		_spew = actor.start_spew()
	if _spew != null:
		actor.pose.jerk = lerpf(actor.pose.jerk, 1.0, 0.3)
		actor.pose.shake = 0.8 * sin((_elapsed - GULP) * 4.0)
		_spew.global_position = lip
	if _next < _spots.size() and _elapsed >= RUN_FROM + 0.3 * _next:
		actor.slime.pour(_spew.lands_at(), _spots[_next], randf_range(2.1, 2.6), actor.slime_life)
		_next += 1
	if _elapsed >= LENGTH:
		state_machine.change_state(&"Chase")

func exit() -> void:
	if _spew != null:
		actor.stop_spew(_spew)
	_spew = null
	actor.pose.calm()
	actor.tongue.tucked = false
