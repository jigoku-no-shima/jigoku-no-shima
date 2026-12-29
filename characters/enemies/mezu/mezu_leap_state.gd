## Jumps onto the spot where the player stood and brings both halves down on it.
## The spot stops following them well before he leaves the ground
extends State

const LOCK_AT := 0.3
const OFF_AT := 0.5
const LAND_AT := 0.96
const END := 1.95
const SHORT := 1.5
const LEAD := 0.45
const TURN_IN := 420.0

var _elapsed: float = 0.0
var _spot: Vector3
var _start: Vector3
var _locked: bool = false
var _landed: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_locked = false
	_landed = false
	actor.rest_special(&"Leap")
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.play_anim(&"leap", 0.12)
	_spot = _wanted()
	actor.marker.show_circle(0.0, actor.leap_radius, LAND_AT, LAND_AT + 0.12, false, true)
	actor.marker.global_position = _spot

func _wanted() -> Vector3:
	var player: Node3D = actor.get_player()
	var toward: Vector3 = (player.global_position + actor._player_drift * LEAD - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	return actor.ground_at(actor.global_position + toward.limit_length(actor.leap_farthest))

func _ahead() -> float:
	return actor.horizontal_distance_to(_spot)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	if actor.get_player() == null or actor.player_gone():
		actor.give_up_chase()
		return
	if not _locked:
		_spot = actor.marker.glide_to(_wanted(), delta)
		_locked = _elapsed >= LOCK_AT
	if _elapsed < OFF_AT:
		actor.turn_toward(_spot, TURN_IN, delta)
	if _elapsed >= OFF_AT and _elapsed < LAND_AT:
		var way: Vector3 = (_spot - actor.global_position).slide(Vector3.UP).normalized() * maxf(_ahead() - SHORT, 0.0) / maxf(LAND_AT - _elapsed, delta)
		actor.velocity.x = way.x if actor.can_step_toward(way.normalized()) else 0.0
		actor.velocity.z = way.z if actor.can_step_toward(way.normalized()) else 0.0
	else:
		actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	if not _landed and _elapsed >= LAND_AT:
		_landed = true
		_land()
	if _elapsed >= END:
		state_machine.change_state(&"Chase")

func _land() -> void:
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.burst_ground(_spot, actor.leap_radius * 0.7, 0.0, 1.5, actor.stamp_sound)
	actor._shake(3.0)
	var player := actor.get_player() as Player
	if player != null and player.is_alive() and not actor.player_calms_enemies() and player.is_on_floor() and _holds(player.global_position, 0.0):
		player.hurtbox.take_hit(actor.leap_damage, actor.global_position, true)

func _holds(point: Vector3, slack: float) -> bool:
	var off := point - _spot
	return Vector2(off.x, off.z).length() <= actor.leap_radius + slack and absf(off.y) < 2.0

func threatens(point: Vector3, slack: float) -> bool:
	return not _landed and _holds(point, slack)

func can_break_off() -> bool:
	return _elapsed < OFF_AT or _landed

func exit() -> void:
	actor.marker.hide_marker()
